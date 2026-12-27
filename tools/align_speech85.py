"""Offline forced alignment for the game's Russian dialogue.

python tools/align_speech85.py path/to/model_folder path/to/scratch [ffmpeg]
Requires numpy, onnxruntime, and the pinned model & vocab in docs/SPEECH_85.md.
The scratch cache contains local spectra and network outputs only.
"""
import hashlib
import json
from pathlib import Path
import re
import subprocess
import sys
import time
import numpy as np

ROOT = Path(__file__).resolve().parents[1]
DATA = ROOT / "assets/data"
VOICE = ROOT / "assets/audio/sfx"

def lines(tree):
    if isinstance(tree, dict):
        if "clip" in tree:
            yield tree["clip"], tree.get("speech", tree.get("text", ""))
        for item in tree.values():
            yield from lines(item)
    elif isinstance(tree, list):
        for item in tree:
            yield from lines(item)


def scripts():
    records = {}
    for path in sorted(DATA.glob("*.json")):
        data = json.loads(path.read_text(encoding="utf-8-sig"))
        records.update(lines(data))
    for file, prefix in [("road_october", "road"), ("homecoming", "home"), ("act3/connection", "post")]:
        speech = json.loads((DATA / (file + ".json")).read_text(encoding="utf-8"))["speech"]
        for key, row in speech.items():
            name = prefix + "_" + key
            if (VOICE / (name + ".ogg")).is_file():
                records[name] = row[1]
    return records

MODEL_HASH = '027f226a26c4ad2bb8cd6e4f56038b9013afc3cf6ccf2cdf9aecb092c3726344'


def analyse(key, ffmpeg, net):
    source = VOICE / (key + '.ogg')
    raw = subprocess.check_output([ffmpeg, '-nostdin', '-v', 'error', '-threads', '1',
                                   '-i', str(source), '-ac', '1', '-ar', '16000', '-f', 'f32le', '-'])
    sound = np.frombuffer(raw, '<f4')
    norm = (sound - sound.mean()) / np.sqrt(sound.var() + 1.e-7)
    values = {'input_values': norm[None, :], 'attention_mask': np.ones((1, len(norm)), 'int64')}
    logits = net.run(None, {v.name: values[v.name] for v in net.get_inputs()})[0][0]
    assert logits.shape[1] == 39 and np.isfinite(logits).all()
    # Hann-window spectra centred at 5, 15, 25 ... ms. The final partial
    # block is deliberate, so sampling past the last frame always rests.
    n = (len(sound) + 159) // 160
    frames = np.pad(sound, (240,480))[np.arange(n)[:,None]*160 + np.arange(640)]
    power = abs(np.fft.rfft(frames*np.hanning(640)))**2
    bins = [3,14,25,42,76,133,204,315]
    bands = np.stack([np.sqrt(power[:,a:b].sum(1)) for a,b in zip(bins,bins[1:])], axis=-1)
    return logits.astype('f'), bands.astype('f')


def extract(model, temp, ffmpeg):
    import onnxruntime as ort
    file = model / 'model_quantized.onnx'
    assert hashlib.sha256(file.read_bytes()).hexdigest() == MODEL_HASH, 'unexpected network'
    opt = ort.SessionOptions()
    opt.intra_op_num_threads = 5
    opt.inter_op_num_threads = 1
    opt.log_severity_level = 3
    net = ort.InferenceSession(str(file), sess_options=opt, providers=['CPUExecutionProvider'])
    print([(a.name,a.type,a.shape) for a in net.get_inputs()], flush=True)
    vocab = json.loads((model/'vocab.json').read_text(encoding='utf-8'))
    letters = {i: k for k,i in vocab.items()}
    todo = sorted(scripts())
    temp.mkdir(parents=True,exist_ok=True)
    start = time.perf_counter()
    for i, key in enumerate(todo,1):
        save = temp / (key + '.npz')
        source = VOICE / (key + '.ogg')
        if save.exists() and save.stat().st_mtime >= source.stat().st_mtime:
            continue
        scores, bands = analyse(key,ffmpeg,net)
        np.savez(save, logits=scores, bands=bands)
        if i<5 or i%20 == 0 or i==len(todo):
            ids = scores.argmax(1)
            raw = ''.join(letters[j] for j in ids[np.r_[True,ids[1:]!=ids[:-1]]] if j)
            print(i, key, round(time.perf_counter()-start,1), raw, flush=True)
    return vocab


# Indices of the ten poses in performance84.gd. Ignore signs, which have
# no pose of their own, but keep them as CTC alignment states.
GROUP = {c: n for n, letters in enumerate(('', 'пб', 'м', 'фв', 'сзшжщцч', 'тднлр',
                                          'аяэе', 'оёую', 'иы', 'кгхй')) for c in letters}
HEIGHT = np.array([0., .0, .0, .18, .16, .30, .98, .61, .38, .32])


def align_ctc(score, text, vocab):
    """Monotonic CTC Viterbi alignment with blank and repeat constraints."""
    phrase = '|'.join(re.findall('[а-яё]+', text.lower()))
    target = np.array([vocab[c] for c in phrase])
    # Force the script, even where an unstressed vowel sounds different.
    seq = np.zeros(2 * len(target) + 1, 'int32')
    seq[1::2] = target
    previous = np.full(seq.size, -1.e9)
    previous[0] = 0.
    jumps = np.zeros((len(score), len(seq)), 'int8')
    can_skip = (seq[2:] != seq[:-2]) & (seq[2:] != 0)
    candidates = np.full((3, len(seq)), -1.e9)
    columns = np.arange(len(seq))
    for k, row in enumerate(score):
        candidates[0] = previous
        candidates[1, 1:] = previous[:-1]
        candidates[2, 2:] = np.where(can_skip, previous[:-2], -1.e9)
        jumps[k] = candidates.argmax(axis=0)
        previous = candidates[jumps[k], columns] + row[seq]
    state = len(seq) - 1 - int(previous[-2] > previous[-1])
    if previous[state] < -1.e8:
        raise ValueError('recording too short for script: ' + text)
    path = np.empty(len(score), 'int32')
    for k in range(len(score)-1, -1, -1):
        path[k] = state
        state -= int(jumps[k, state])
    # The centre of a Wav2Vec2 receptive field is at 12.5 + 20*k ms.
    spans = np.searchsorted(path, np.arange(1, len(seq)+1))
    phones = []
    for j,c in enumerate(phrase):
        if c not in GROUP:
            continue
        a, b = spans[j*2:j*2+2]
        peak = a + np.argmax(score[a:b, target[j]])
        phones.append((c, int(2*peak+1)))
    return phones


def smooth(a, width):
    window = np.arange(-3*width,3*width+1)
    kernel = np.exp(-.5 * (window / width)**2)
    return np.convolve(a, kernel/kernel.sum(), 'same')


def bake(logits, bands, text, vocab):
    phones = align_ctc(logits, text, vocab)
    n = len(bands)
    amp = np.linalg.norm(bands,axis=1)
    # Energy describes jaw excursion. Suppress the quiet reflections
    # after a word, which would otherwise animate a second syllable.
    ref = max(float(np.percentile(amp,93)), 1.e-6)
    vol = np.clip(amp / ref, 0., 1.)
    energy = np.clip((20*np.log10(1.e-6+vol) + 41.) / 38., 0., 1.)
    hiss = np.linalg.norm(bands[:,5:],axis=1) / (amp+1.e-6)
    labels = np.zeros(n, dtype=int)
    anchor = np.array([t for c,t in phones])
    for j, (c,t) in enumerate(phones):
        # Split adjacent letters between their acoustic peaks. Long
        # blank states do not imply that the preceding vowel is held.
        a = (anchor[j-1]+t+1)//2 if j else 0
        b = (t+anchor[j+1]+1)//2 if j+1<len(phones) else n
        a, b = max(a,t-9), min(b,t+14)
        pose = GROUP[c]
        if c=='о':
            # Reduce short, weak unstressed o. Avoid rounding every
            # orthographic o in quick unstressed syllables.
            if b-a<=6 and vol[a:b].max()<.74:
                pose = 6
        if c=='е' and b-a<7:
            pose = 8
        labels[a:b] = pose
    labels[(energy < .13)] = 0
    labels[(hiss > .64) & (energy>.24) & (labels!=3)] = 4
    # /p/ and /b/ are closures BEFORE the release burst. Find the
    # local energy rise instead of making lips close on the next vowel.
    for j,(c,t) in enumerate(phones):
        if c not in 'пбмфв':
            continue
        prev = anchor[j-1] if j else -30
        nxt = anchor[j+1] if j+1<len(phones) else n+1
        if c in 'пб':
            lo, hi = max(1,t-2), min(n-1,nxt,t+5)
            rise = vol[lo:hi] - vol[lo-1:hi-1] + .23*hiss[lo:hi]*energy[lo:hi]
            stop = min(nxt, max(t+1, lo+int(rise.argmax())))
            a = max(0,t-6,min(t-2,(prev+t)//2-1))
            labels[a:stop] = 1
            if stop<nxt and j+1<len(phones):
                tail = labels[stop:min(t+14,nxt)]
                tail[tail==1] = GROUP[phones[j+1][0]] if energy[stop]>.22 else 0
        else:
            a = max(0,t-5,min(t-1,(prev+t)//2))
            b = min(n,t+7,max(t+2,(t+nxt+1)//2))
            labels[a:b] = GROUP[c]
    # Articulators move on different time scales. The jaw is slower
    # than the lip seal, slightly leading the nucleus of a vowel.
    base = HEIGHT[labels]*(.47+.53*np.sqrt(vol))
    base[energy<.11] = 0.
    jaw = smooth(base, 2)
    jaw = .62*jaw+.38*np.r_[jaw[1:],0.]
    jaw *= 1.-.91*np.isin(labels,(1,2))
    jaw[(labels==0) & (smooth(energy,2)<.09)] = 0.
    jaw[:2] = 0.
    jaw[-2:] = 0.
    def hexes(data):
        return ''.join('0123456789ABCDEF'[j] for j in np.rint(data*15).astype(int))
    return [''.join(map(str,labels)), hexes(energy), hexes(jaw)]


def compile_all(temp, vocab):
    records = {}
    for key,text in sorted(scripts().items()):
        with np.load(temp/(key+'.npz')) as z:
            records[key] = bake(z['logits'],z['bands'],text,vocab)
    dest = DATA/'performance84.json'
    dest.write_text(json.dumps(records,indent=1)+'\n', encoding='utf-8',newline='\n')
    print(len(records),'clips,',sum(len(row[0]) for row in records.values()),'samples at 100 Hz')


def main():
    if len(sys.argv) not in (3,4):
        raise SystemExit(__doc__)
    cache = Path(sys.argv[2])
    dictionary = extract(Path(sys.argv[1]),cache,sys.argv[3] if len(sys.argv)>3 else 'ffmpeg')
    compile_all(cache,dictionary)


if __name__ == '__main__':
    main()
