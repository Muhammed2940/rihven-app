# Siyer çevirilerini (tool/siyer_ceviri_en.py, _ar.py) assets/siyer/siyer_<dil>.json olarak yazar.
# İngilizce ayet mealleri siyer_ayetler.json'a 'en' alanı olarak eklenir (Saheeh International).
import json, os, sys, importlib.util
kok = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
tr = json.load(open(os.path.join(kok, 'assets/siyer/siyer_tr.json'), encoding='utf-8'))
for dil in ('en', 'ar'):
    spec = importlib.util.spec_from_file_location('c', os.path.join(kok, f'tool/siyer_ceviri_{dil}.py'))
    m = importlib.util.module_from_spec(spec); spec.loader.exec_module(m)
    out = {'_kaynak': m.KAYNAK, 'donemler': [], 'duraklar': []}
    for d in tr['donemler']:
        b, a = m.DONEMLER[d['id']]
        out['donemler'].append({**d, 'baslik': b, 'alt': a})
    for d in tr['duraklar']:
        h, y, b, yer, an, ib = m.DURAKLAR[d['id']]
        assert len(an) == len(d['anlatim']), d['id']
        out['duraklar'].append({**d, 'hicri': h, 'yas': y, 'baslik': b, 'yer': yer, 'anlatim': an, 'ibret': ib})
    assert len(out['duraklar']) == len(tr['duraklar'])
    json.dump(out, open(os.path.join(kok, f'assets/siyer/siyer_{dil}.json'), 'w', encoding='utf-8'), ensure_ascii=False, indent=1)
if len(sys.argv) > 1:
    en = json.load(open(sys.argv[1], encoding='utf-8'))
    en['9:108'] = ('A mosque founded on righteousness from the first day is more worthy for you to stand in. Within it '
                   'are men who love to purify themselves; and Allah loves those who purify themselves.')
    en['5:3'] = 'This day I have perfected for you your religion and completed My favor upon you and have approved for you Islam as religion.'
    p = os.path.join(kok, 'assets/siyer/siyer_ayetler.json')
    a = json.load(open(p, encoding='utf-8'))
    for k in a: a[k]['en'] = en[k]
    json.dump(a, open(p, 'w', encoding='utf-8'), ensure_ascii=False, indent=1)
print('tamam')
