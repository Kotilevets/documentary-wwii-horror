"""Per-syllable retiming and Russian mouth poses used by align_speech85.py.

The keys are an offline alphabet, not an instruction to pronounce a word.
The renderer crossfades lip shape separately from the slower jaw.
"""
from pathlib import Path
import json
import numpy as np

STRESS = json.loads(Path(__file__).with_name('stress86.json').read_text(encoding='utf-8'))
VOWELS = 'аояеёэиыую'
# 0-9 keep the previous meanings. A-F distinguish sounds previously
# collapsed into the same pose, e.g. и/ы, о/у, с/ш and с/ч.
POSE = {ch: i for i, chars in enumerate(('', 'пб', 'м', 'фв', 'сзц', 'тднлр', 'ая',
                                         'оё', 'и', 'йкгх', 'ую', 'еэ', 'шж', 'чщ', '', 'ы'))
        for ch in chars}
HEIGHT = np.array([0.,0.,0.,.165,.17,.285,.96,.73,.365,.32,.46,.54,.245,.21,.56,.395])
# Corrections checked against specific takes. Half-open intervals in
# centiseconds. They change articulation only, never dialogue timing.
EDITS = {
    # Release the first unstressed vowel before the stop in об-.
    'bank_1_6': ('не обгорели', [(408,412,'E'),(412,416,'1')]),
    'way_2_0': ('обмотал', [(478,482,'E'),(482,486,'1'),(486,491,'2')]),
    'way_4_5': ('обложке', [(252,256,'E'),(256,261,'1')]),
    'wood_2_6': ('обгоревшая', [(48,52,'E'),(52,57,'1')]),
    # Vowels between short consonants, and a soft glide into silence.
    'fishing_03': ('теперь жди', [(10,15,'8'),(15,21,'1'),(21,27,'B')]),
    'apples_02': ('тебе одно', [(40,44,'8'),(44,51,'1'),(51,59,'B')]),
    'path_0_5b': ('крошечной', [(25,30,'C'),(30,34,'8'),(34,41,'D')]),
    'bank_2_2b': ('прочитали', [(446,450,'D'),(450,453,'8')]),
    'bank_2_2': ('теперь ты', [(563,568,'8'),(568,573,'1'),(573,579,'B')]),
    'tape_04': ('ну, спрашивай', [(18,41,'A'),(43,58,'4')]),
    'way_0_3': ('коля, заходи', [(49,55,'E')]),
    'morning_02': ('моя.', [(50,56,'E'),(59,79,'0')]),
    'behind_04': ('гляди сюда', [(142,148,'E')]),
    'lida_04': ('вот она', [(216,222,'E')]),
    'post_stove': ('спрячь за пазуху', [(18,23,'1'),(26,33,'6'),(33,40,'D')]),
    'farewell_16': ('от папы', [(153,159,'E'),(159,164,'5'),(165,171,'1')]),
}


def syllables(key, phones):
    stress = iter(STRESS.get(key, ''))
    for ch,t in phones:
        vowel = ch in VOWELS
        marked = next(stress, ch) if vowel else ch
        if marked.lower().replace('ё','е') != ch.replace('ё','е'):
            raise ValueError(f'{key}: changed vowels, update stress86.json')
        stressed = marked.isupper() or ch=='ё'
        symbol = marked.lower() if vowel else ch
        pose = POSE[symbol]
        if not stressed and key in STRESS:
            if ch in 'оа':
                pose = 14
            elif ch in 'яе':
                pose = 8
        yield ch,t,pose,stressed
    if next(stress, None) is not None:
        raise ValueError(f'{key}: fewer vowels, update stress86.json')


def gestures(key, text, phones, volume, energy, hiss, bands):
    """Return labels and relative opening, sampled at the 10 ms acoustic centres."""
    n = len(energy)
    labels = np.zeros(n, dtype=np.int16)
    peaks = np.array([t for ch,t in phones])
    events = list(syllables(key, phones))
    stress = np.zeros(n)
    # Centre the vowel on voiced energy. Avoid using the hiss of a
    # preceding sibilant as evidence for widening the mouth on a vowel.
    sonority = np.linalg.norm(bands[:,:4],axis=1) / (np.linalg.norm(bands,axis=1)+1.e-6)
    nucleus = energy * (sonority+.12) * np.sqrt(volume)
    for j,(ch,t,pose,strong) in enumerate(events):
        prev = peaks[j-1] if j else -40
        nxt = peaks[j+1] if j+1<len(events) else n+40
        a = max(0,t-9,(prev+t+1)//2)
        b = min(n,t+14,(t+nxt+1)//2)
        if ch in VOWELS:
            # A sustained final vowel can reach much further than the
            # original CTC spike. Never extend across an acoustic gap.
            limit = min(n,t+27,(t+nxt+1)//2)
            while b<limit and energy[b]>.52 and sonority[b]>.45 and energy[b-1]>.40:
                b += 1
            if strong:
                stress[a:b] = 1.
        labels[a:b] = pose
    labels[energy<.13] = 0

    # A hiss is useful inside a sibilant. It must not turn every release
    # of т or к, weak vowel or labiodental into the same teeth pose.
    for j,(ch,t,pose,strong) in enumerate(events):
        prev = peaks[j-1] if j else -40
        nxt = peaks[j+1] if j+1<len(events) else n+40
        a = max(0,t-3,(prev+t+1)//2)
        b = min(n,t+5,(t+nxt+1)//2)
        if ch in 'шщжчсзц':
            for i in range(a-1,max(-1,a-4),-1):
                if hiss[i]<.63 or energy[i]<.22 or i<=prev: break
                labels[i] = pose
        elif ch in VOWELS and a<b:
            focus = a + int(np.argmax(nucleus[a:b]))
            if energy[focus]>.25:
                labels[max(a,focus-1):min(b,focus+2)] = pose

    # A release burst generally follows closure. Protect the preceding
    # nucleus and the following one even at very fast speaking rates.
    for j,(ch,t,pose,strong) in enumerate(events):
        if ch not in 'пбмфв':
            continue
        prev = peaks[j-1] if j else -40
        nxt = peaks[j+1] if j+1<len(events) else n+40
        start = max(0,t-6,min(t-2,(prev+t)//2-1), prev+1)
        if ch in 'пб':
            lo,hi = max(1,t-2),min(n-1,nxt,t+5)
            rise = volume[lo:hi]-volume[lo-1:hi-1]+.23*hiss[lo:hi]*energy[lo:hi]
            stop = min(nxt,max(t+1,lo+int(rise.argmax()) if hi>lo else t+1))
            end = min(n,t+14,nxt)
            if stop<end and j+1<len(events):
                tail = labels[stop:end]
                tail[tail==1] = events[j+1][2] if energy[stop]>.22 else 0
        else:
            start = max(0,t-5,min(t-1,(prev+t)//2),prev+1)
            stop = min(n,t+7,max(t+2,(t+nxt+1)//2),nxt)
        # Clear any remnants of the old half-interval before the seal.
        if j>0 and events[j-1][0] in VOWELS:
            tail = labels[prev:start]
            tail[tail==pose] = events[j-1][2]
        labels[start:stop] = pose

    if key in EDITS:
        phrase, edits = EDITS[key]
        if phrase not in text.lower():
            raise ValueError(f'{key}: revise take-specific timing for {phrase}')
        for a,b,code in edits:
            if not 0<=a<b<=n:
                raise ValueError(f'{key}: timing outside recording')
            labels[a:b] = int(code,16)
    # Centre the lift of the jaw on vowel energy. Two neighbouring
    # vowels with identical lip rounding can have different amplitudes.
    drive = .42+.43*np.sqrt(volume)+.10*sonority+.1*stress
    base = HEIGHT[labels]*np.minimum(1.,drive)
    base[energy<.11] = 0.
    return labels, base
