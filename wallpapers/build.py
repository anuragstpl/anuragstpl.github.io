# build.py: writes the two wallpaper pages from one source.
#   wallpapers/index.html      the store: Payhip buttons, the custom-city order
#   wallpapers/buy/index.html  the Digistore24 sales page: Digistore24 buttons only, trust badge, affiliate code
import os, html
HERE = os.path.dirname(os.path.abspath(__file__))
VIDEO = 'EHWW7aUnYaY'
PACKS = [
    ('australia', 'Australia', 'Sydney, Melbourne, Brisbane, Perth, Adelaide, Canberra, Hobart, Darwin, Gold Coast, Cairns', 'Wr8oO', 805761),
    ('india', 'India', 'Delhi, Mumbai, Kolkata, Chennai, Bengaluru, Hyderabad, Jaipur, Agra, Varanasi, Lucknow', 'ULBku', 805762),
    ('usa', 'USA', 'New York, Los Angeles, Chicago, San Francisco, Las Vegas, Miami, Washington, Seattle, Boston, New Orleans', '7wQT5', 805763),
    ('canada', 'Canada', 'Toronto, Vancouver, Montreal, Quebec City, Ottawa, Calgary, Edmonton, Winnipeg, Halifax, Victoria', 'RaKjq', 805764),
    ('indonesia', 'Indonesia', 'Jakarta, Surabaya, Bandung, Yogyakarta, Denpasar, Medan, Semarang, Makassar, Malang, Bogor', '8k6gE', 805765),
    ('malaysia', 'Malaysia', 'Kuala Lumpur, George Town, Malacca, Johor Bahru, Ipoh, Kota Kinabalu, Kuching, Putrajaya, Shah Alam, Kota Bharu', '1lJfN', 805766),
]
BUNDLE = ('R6pAn', 805767)
CUSTOM = os.environ.get("CUSTOM_PAYHIP", "https://payhip.com/b/g6QcS")          # the Payhip link of the custom-city product, once it exists
DS_BADGE = '<!-- Begin of Digistore24 Trusted Badge Code -->\n<script type="text/javascript" src="https://www.digistore24.com/trusted-badge/50948/6mT47kAzVwaSa3l/salespage"></script>\n<!-- End of Digistore24 Trusted Badge Code -->'

CSS = """@font-face{font-family:'Fraunces';font-weight:600;font-display:swap;src:url('/fonts/fraunces-latin-600-normal.woff2') format('woff2')}@font-face{font-family:'DM Sans';font-weight:400;font-display:swap;src:url('/fonts/dm-sans-latin-400-normal.woff2') format('woff2')}@font-face{font-family:'DM Sans';font-weight:700;font-display:swap;src:url('/fonts/dm-sans-latin-700-normal.woff2') format('woff2')}
:root{--bg:#F6F1E6;--ink:#1F2944;--muted:#5d6479;--navy:#2F3F63;--gold:#F3C35B;--line:#ded5c3;--card:#fffaf0;--night:#1b1f33}
*{box-sizing:border-box}body{margin:0;background:var(--bg);color:var(--ink);font:17px/1.6 'DM Sans',system-ui,sans-serif;-webkit-font-smoothing:antialiased}
a{color:var(--navy)}.wrap{max-width:1100px;margin:0 auto;padding:0 24px}
.top{display:flex;justify-content:space-between;align-items:center;padding:18px 0;font-size:15px}.top a{color:var(--muted);text-decoration:none}
h1,h2,h3{font-family:'Fraunces',Georgia,serif;font-weight:600;letter-spacing:-.02em;line-height:1.1;margin:0}
.hero{display:grid;grid-template-columns:1fr 1.15fr;gap:44px;align-items:center;padding:24px 0 56px}
.hero h1{font-size:clamp(38px,5.2vw,60px)}.lead{color:var(--muted);font-size:19px;margin:18px 0 26px;max-width:32em}
.video{width:100%;aspect-ratio:16/9;border:0;border-radius:18px;background:#000;box-shadow:0 24px 60px rgba(31,41,68,.28)}
.cta{display:flex;flex-wrap:wrap;gap:12px;align-items:center}
.btn{display:inline-flex;flex-direction:column;background:var(--navy);color:#fff;text-decoration:none;padding:12px 22px;border-radius:14px;font-weight:700;font-size:17px;line-height:1.25;text-align:left}
.btn small{font-weight:400;font-size:13px;opacity:.82}.btn.alt{background:transparent;color:var(--navy);box-shadow:inset 0 0 0 2px var(--navy)}
.btn.gold{background:var(--gold);color:var(--ink)}
.btn:focus-visible,a:focus-visible{outline:3px solid var(--gold);outline-offset:3px}
.note{color:var(--muted);font-size:14px;margin-top:12px;max-width:40em}
section{padding:52px 0;border-top:1px solid var(--line)}
h2{font-size:clamp(28px,3.4vw,38px);margin-bottom:14px}p{margin:0 0 12px}
.feats{display:grid;grid-template-columns:repeat(3,1fr);gap:28px;margin-top:26px}
.feats figure{margin:0}.feats img{width:100%;aspect-ratio:4/3;object-fit:cover;border-radius:12px;box-shadow:0 10px 30px rgba(31,41,68,.14)}
.feats h3{font-size:21px;margin:14px 0 6px}.feats p{color:var(--muted);font-size:16px}
.packs{display:grid;grid-template-columns:repeat(2,1fr);gap:26px;margin-top:24px}
.pack{background:var(--card);border:1px solid var(--line);border-radius:16px;overflow:hidden;display:flex;flex-direction:column}
.pack img{width:100%;display:block;aspect-ratio:16/9;object-fit:cover}
.pack .body{padding:18px 20px 20px;display:flex;flex-direction:column;gap:10px;flex:1}
.pack h3{font-size:24px}.pack .cities{color:var(--muted);font-size:15px;flex:1}
.pack .row{display:flex;justify-content:space-between;align-items:center;gap:12px}
.price{font-family:'Fraunces',serif;font-size:30px}
.pack details summary{cursor:pointer;color:var(--navy);font-size:15px}.pack details img{margin-top:10px;border-radius:8px;aspect-ratio:auto}
.bundle{display:grid;grid-template-columns:1.1fr 1fr;gap:36px;align-items:center;background:var(--night);color:#eef0f7;border-radius:20px;padding:34px;margin-top:30px}
.bundle img{width:100%;border-radius:12px}.bundle h3{font-size:32px;color:#fff}.bundle p{color:#c9cee0}.bundle .price{color:var(--gold);font-size:40px}
.bundle s{color:#8d93a8;font-size:20px;margin-left:8px}
table{border-collapse:collapse;width:100%;font-size:16px}td{padding:11px 8px;border-bottom:1px solid var(--line);vertical-align:top}td:first-child{font-weight:700;width:190px}
details.faq{border-bottom:1px solid var(--line);padding:14px 0}details.faq summary{cursor:pointer;font-weight:700}details.faq p{color:var(--muted);margin:10px 0 0}
.custom{display:grid;grid-template-columns:1fr 1fr;gap:36px;align-items:center}
.custom ol{padding-left:20px;color:var(--muted)}.custom img{width:100%;border-radius:14px;box-shadow:0 14px 40px rgba(31,41,68,.18)}
footer{padding:36px 0 70px;color:var(--muted);font-size:14px;border-top:1px solid var(--line)}
@media(max-width:860px){.hero,.bundle,.custom{grid-template-columns:1fr}.feats{grid-template-columns:1fr}.packs{grid-template-columns:1fr}}
"""

def page(mode):
    ds = mode == 'ds'
    rel = '../' if ds else ''
    def buy(p, n_ds, label, sub):
        url = f'https://www.checkout-ds24.com/product/{n_ds}/' if ds else f'https://payhip.com/b/{p}'
        return f'<a class="btn" href="{url}">{label}<small>{sub}</small></a>'
    head = f"""<!doctype html>
<html lang="en"><head>
<meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>Living City Wallpapers: 60 hand-drawn cities that move on your desktop</title>
<meta name="description" content="Moving, hand-drawn city wallpapers for Windows, Linux, Lively, Wallpaper Engine and Mac. 10 cities per country: Australia, India, USA, Canada, Indonesia, Malaysia. $5 a pack or $15 for all 60 cities.">
<link rel="canonical" href="https://anuragstpl.github.io/wallpapers/{'buy/' if ds else ''}">
<link rel="icon" href="/maquette/img/favicon-32.png">
<meta property="og:type" content="website"><meta property="og:title" content="Living City Wallpapers: 60 cities that move on your desktop">
<meta property="og:description" content="Traffic, crowds, ferries, metros and planes, day and night by your clock. $5 a country pack, $15 for all six.">
<meta property="og:image" content="https://anuragstpl.github.io/wallpapers/img/og.jpg"><meta name="twitter:card" content="summary_large_image">
"""
    if ds:
        head += """<!-- Digistore24 affiliate tracking -->
<script src="https://www.digistore24-scripts.com/service/digistore.js"></script>
<script>try{ if (window.digistorePromocode) digistorePromocode({ "product_id": 805767, "adjust_domain": true }); }catch(e){}</script>
"""
    head += f'<style>{CSS}</style></head><body>\n<div class="wrap">\n'
    top = '<div class="top"><span></span><a href="https://www.youtube.com/@everythingfromAI">YouTube</a></div>' if ds else \
          '<div class="top"><a href="/">All apps</a><a href="https://www.youtube.com/@everythingfromAI">YouTube</a></div>'
    bundle_btn = buy(BUNDLE[0], BUNDLE[1], 'Get all 60 cities for $15', 'Six zips, one payment')
    hero = f"""<div class="hero">
 <div>
  <h1>Hand-drawn cities that live on your desktop.</h1>
  <p class="lead">Each wallpaper is an inked city that never stops moving: cabs and autos in their lanes, crowds in the bazaars, ferries on the water, metros overhead and planes taking off. Ten cities for each of six countries.</p>
  <div class="cta">{bundle_btn}<a class="btn alt" href="#packs">Choose one country<small>$5 for 10 cities</small></a></div>
  <p class="note">For Windows and Linux, with files for Lively Wallpaper, Wallpaper Engine and Plash (Mac). One payment, no subscription.</p>
 </div>
 <iframe class="video" src="https://www.youtube-nocookie.com/embed/{VIDEO}" title="Living City Wallpapers in 48 seconds" allow="encrypted-media; picture-in-picture" allowfullscreen loading="lazy"></iframe>
</div>
"""
    feats = f"""<section>
 <h2>What the wallpaper does</h2>
 <p style="color:var(--muted);max-width:44em">It isn't a looping video. The city is drawn live, so it never repeats the same minute twice.</p>
 <div class="feats">
  <figure><img src="{rel}img/streets.jpg" alt="New York with cabs, ferries and a bridge" loading="lazy"><h3>Every street moves</h3><p>Cars, buses, bikes and people keep their lanes and pavements. Ferries cross the harbour and trains run on the metro line.</p></figure>
  <figure><img src="{rel}img/night.jpg" alt="Kuala Lumpur at night with lit windows and street lamps" loading="lazy"><h3>Night by your clock</h3><p>From 7 pm to 6 am the city turns to night: windows light up and the street lamps come on, then morning comes back on its own.</p></figure>
  <figure><img src="{rel}img/tour.jpg" alt="A close view of Agra's Taj Mahal" loading="lazy"><h3>A slow tour of the sights</h3><p>Every 40 seconds the view glides to another landmark, then back to the whole city. When your computer starts, the city inks itself in first.</p></figure>
 </div>
</section>
"""
    cards = ''
    for slug, name, cities, payhip, dsid in PACKS:
        cards += f"""  <article class="pack" id="{slug}">
   <img src="{rel}img/cover-{slug}.jpg" alt="Four of the {name} cities, hand-drawn" loading="lazy">
   <div class="body">
    <h3>{name}</h3>
    <p class="cities">{cities}</p>
    <details><summary>See all 10 cities</summary><img src="{rel}img/cities-{slug}.jpg" alt="All ten {name} cities" loading="lazy"></details>
    <div class="row"><span class="price">$5</span>{buy(payhip, dsid, f'Buy {name}', '10 cities, one zip')}</div>
   </div>
  </article>
"""
    packs = f"""<section id="packs">
 <h2>Six country packs</h2>
 <p style="color:var(--muted)">Each pack is one zip with 10 cities. Famous landmarks where they fit, local traffic and the side of the road each country drives on.</p>
 <div class="packs">
{cards} </div>
 <div class="bundle">
  <img src="{rel}img/cover-bundle.jpg" alt="Six cities from the six packs" loading="lazy">
  <div><h3>All six packs</h3><p>All 60 cities: Australia, India, USA, Canada, Indonesia and Malaysia, as six zips.</p><p><span class="price">$15</span><s>$30</s></p>{buy(BUNDLE[0], BUNDLE[1], 'Get all 60 cities', 'Pay once, keep them for good')}</div>
 </div>
</section>
"""
    inside = """<section>
 <h2>What's in each zip</h2>
 <table>
  <tr><td>Windows 10 and 11</td><td>An app for each city. Double-click it and the city plays behind your desktop icons. Nothing to install; it uses the Edge WebView2 runtime that Windows already has.</td></tr>
  <tr><td>Linux</td><td>An app for each city (x86-64, needs WebKitGTK 4.1).</td></tr>
  <tr><td>Lively Wallpaper</td><td>A file per city to add in Lively, the free wallpaper app for Windows.</td></tr>
  <tr><td>Wallpaper Engine</td><td>A web wallpaper folder per city to import into Wallpaper Engine.</td></tr>
  <tr><td>Mac</td><td>A page per city to add in Plash, the free Mac app that shows a web page as your wallpaper.</td></tr>
  <tr><td>Install guide</td><td>"How to install.txt" with the steps for each of these.</td></tr>
  <tr><td>Size</td><td>About 134 MB per pack. Runs offline.</td></tr>
 </table>
 <p class="note">Each city also shows a small billboard of the maker's own apps, as part of the drawing.</p>
</section>
"""
    if ds:
        faq = """<section>
 <h2>Questions</h2>
 <details class="faq"><summary>How do I get the wallpapers after I pay?</summary><p>Right after payment you are taken to your download page, and Digistore24 also emails you the link. You can download each zip up to 10 times within 90 days, so keep a copy on your computer.</p></details>
 <details class="faq"><summary>Will it slow my computer down?</summary><p>It's drawn live at 30 frames a second instead of playing a large video file. Lively and Wallpaper Engine can also pause it while you use a full-screen app.</p></details>
 <details class="faq"><summary>Does it work on a Mac?</summary><p>Yes, through Plash, a free Mac app that shows a web page as your wallpaper. There isn't a separate Mac app yet.</p></details>
 <details class="faq"><summary>Who handles my payment?</summary><p>Digistore24, the authorised retailer for these wallpapers, handles checkout and payment. Your card details are never shared with the maker. For help with an order, email helpdesk@digistore24.com.</p></details>
 <details class="faq"><summary>Who do I ask about the wallpapers?</summary><p>Write to anuraginsg@gmail.com.</p></details>
</section>
"""
        custom = ''
    else:
        faq = """<section>
 <h2>Questions</h2>
 <details class="faq"><summary>How do I get the wallpapers after I pay?</summary><p>Payhip shows your download right after payment and emails you the link.</p></details>
 <details class="faq"><summary>Will it slow my computer down?</summary><p>It's drawn live at 30 frames a second instead of playing a large video file. Lively and Wallpaper Engine can also pause it while you use a full-screen app.</p></details>
 <details class="faq"><summary>Does it work on a Mac?</summary><p>Yes, through Plash, a free Mac app that shows a web page as your wallpaper. There isn't a separate Mac app yet.</p></details>
 <details class="faq"><summary>Can I buy through Digistore24 instead?</summary><p>Yes: <a href="https://wallpapers.mohalla.shop/">the same packs on Digistore24</a>.</p></details>
 <details class="faq"><summary>Who do I ask?</summary><p>Write to anuraginsg@gmail.com.</p></details>
</section>
"""
        custom_btn = f'<a class="btn gold" href="{CUSTOM}">Order my city for $5<small>You tell us the city at checkout</small></a>' if CUSTOM else ''
        custom = f"""<section id="custom">
 <div class="custom">
  <div>
   <h2>Your own city, drawn for you</h2>
   <p>Don't see your town? Order a living wallpaper of any city in the world for $5.</p>
   <ol>
    <li>At checkout, tell us the city and country, and any places you'd like in it: a landmark, a river, your neighbourhood market.</li>
    <li>We draw it in the same style, with its own streets, traffic and night.</li>
    <li>Within 7 days you get it by email, with the same Windows, Linux, Lively, Wallpaper Engine and Mac files.</li>
   </ol>
   <div class="cta">{custom_btn}</div>
  </div>
  <img src="img/plane.jpg" alt="Lucknow airport with a plane taking off" loading="lazy">
 </div>
</section>
"""
    foot_extra = '<br>Digistore24 is the authorised retailer of these products. Customer service for orders: helpdesk@digistore24.com.' if ds else ''
    foot = f"""</div>
<footer><div class="wrap">Living City Wallpapers by AIPATH DIGINEXT PRIVATE LIMITED. Made with Maquette Studio. Contact: anuraginsg@gmail.com.{foot_extra}</div></footer>
"""
    tail = (DS_BADGE + '\n' if ds else '') + '</body></html>\n'
    return head + top + hero + feats + packs + inside + custom + faq + foot + tail

open(os.path.join(HERE, 'buy', 'index.html'), 'w').write('<!doctype html><meta charset="utf-8"><title>Living City Wallpapers</title><meta http-equiv="refresh" content="0; url=https://wallpapers.mohalla.shop/"><link rel="canonical" href="https://wallpapers.mohalla.shop/"><p><a href="https://wallpapers.mohalla.shop/">Living City Wallpapers on Digistore24</a></p>\n')
open(os.path.join(HERE, 'index.html'), 'w').write(page('store'))
print('written')
