"""Updates rates.json with Meralco's current electricity rate for a typical household (200 kWh a month).

Run daily by .github/workflows/update-rate.yml. The SunForgeX Calculator reads rates.json when it opens.
Source 1: Meralco's monthly rate advisory (https://www.meralco.com.ph/media/advisories).
Source 2: Meralco's "Residential bills at typical consumption levels" PDF for the month.
The file is only rewritten when the month or the rate changes. A rate outside P5-P40 per kWh, or a jump of
more than 30% from the last one, is refused so a misread page never reaches the calculator.
"""
import datetime, html, json, re, subprocess, sys, tempfile, urllib.request

BASE = 'https://www.meralco.com.ph'
UA = 'Mozilla/5.0 (X11; Linux x86_64) SunForgeX-rate-check/1.0'
MONTHS = ['january', 'february', 'march', 'april', 'may', 'june', 'july', 'august',
          'september', 'october', 'november', 'december']


def get(url):
    req = urllib.request.Request(url, headers={'User-Agent': UA, 'Accept': '*/*'})
    with urllib.request.urlopen(req, timeout=60) as r:
        return r.read()


def text_of(page):
    t = re.sub(r'(?is)<(script|style)\b.*?</\1>', ' ', page)
    t = html.unescape(re.sub(r'<[^>]+>', ' ', t))
    return re.sub(r'\s+', ' ', t)


def month_of(slug, text):
    m = re.search(r'(' + '|'.join(MONTHS) + r')-(20\d\d)', slug)
    if m:
        return int(m.group(2)), MONTHS.index(m.group(1)) + 1
    m = re.search(r'\b(' + '|'.join(MONTHS) + r')\s+(20\d\d)\b', text, re.I)
    if m:
        return int(m.group(2)), MONTHS.index(m.group(1).lower()) + 1
    return None


def from_advisory():
    page = get(BASE + '/media/advisories').decode('utf-8', 'replace')
    links = []
    for u in re.findall(r'href="((?:https://www\.meralco\.com\.ph)?/media/(?:advisories|articles)/[a-z0-9-]*rates[a-z0-9-]*)"', page):
        u = u if u.startswith('http') else BASE + u
        if u not in links:
            links.append(u)
    best = None
    for u in links[:4]:
        try:
            t = text_of(get(u).decode('utf-8', 'replace'))
        except Exception as e:
            print('skip', u, e)
            continue
        m = (re.search(r'typical household[^.]{0,80}?\bto\s+P\s?(\d{1,2}\.\d{2,4})', t, re.I)
             or re.search(r'typical household[^.]{0,80}?P\s?(\d{1,2}\.\d{4})', t, re.I))
        ym = month_of(u.rsplit('/', 1)[-1], t)
        if not m or not ym:
            continue
        cand = {'year': ym[0], 'month': ym[1], 'rate': float(m.group(1)), 'source': u}
        if best is None or (cand['year'], cand['month']) > (best['year'], best['month']):
            best = cand
    return best


def from_pdf():
    today = datetime.date.today()
    tries = []
    for k in (1, 0):  # next month first (published around the 10th), then this month
        y, mo = (today.year + (today.month + k - 1) // 12, (today.month + k - 1) % 12 + 1)
        tries.append((y, mo))
    for y, mo in tries:
        url = f'{BASE}/uploads/documents/{mo:02d}-{y}-Residential-Bills.pdf'
        try:
            data = get(url)
        except Exception:
            continue
        with tempfile.NamedTemporaryFile(suffix='.pdf') as f:
            f.write(data)
            f.flush()
            out = subprocess.run(['pdftotext', '-layout', f.name, '-'], capture_output=True, text=True).stdout
        rates = []
        for line in out.splitlines():
            parts = line.split()
            if parts and parts[0] == '200':
                try:
                    v = float(parts[-1].replace(',', ''))
                except ValueError:
                    continue
                if 5 < v < 40:
                    rates.append(v)
        if rates:
            return {'year': y, 'month': mo, 'rate': rates[-1], 'source': url}
    return None


def main(path):
    try:
        old = json.load(open(path, encoding='utf-8'))
    except Exception:
        old = {}
    got = None
    for fn in (from_advisory, from_pdf):
        try:
            got = fn()
        except Exception as e:
            print(fn.__name__, 'failed:', e)
        if got:
            break
    if not got:
        print('No rate found; rates.json left as it is.')
        return 0
    rate = round(got['rate'], 4)
    if not 5 < rate < 40:
        print('Refused: rate out of range', rate)
        return 1
    if old.get('rate') and abs(rate - old['rate']) / old['rate'] > 0.30:
        print('Refused: rate moved more than 30%', old['rate'], '->', rate)
        return 1
    month = f"{got['year']}-{got['month']:02d}"
    if old.get('month') and month < old['month']:
        print('Found an older month', month, 'than rates.json', old['month'], '- no change.')
        return 0
    if old.get('month') == month and old.get('rate') == rate:
        print('No change:', month, rate)
        return 0
    new = {
        'provider': 'Meralco',
        'basis': 'typical household, 200 kWh a month',
        'month': month,
        'monthLabel': MONTHS[got['month'] - 1].title() + ' ' + str(got['year']),
        'rate': rate,
        'unit': 'PHP/kWh',
        'previous': old.get('rate') if old.get('month') != month else old.get('previous'),
        'source': got['source'],
        'updated': datetime.datetime.now(datetime.timezone.utc).strftime('%Y-%m-%dT%H:%M:%SZ'),
    }
    with open(path, 'w', encoding='utf-8') as f:
        json.dump(new, f, indent=2)
        f.write('\n')
    print('Updated:', month, rate)
    return 0


if __name__ == '__main__':
    sys.exit(main(sys.argv[1] if len(sys.argv) > 1 else 'rates.json'))
