#!/usr/bin/env bash
set -e

echo "Spoustim generovani webu bankovnibonusy.cz (data.json + referrals.json + CRO/SEO 2026)..."

if ! command -v python3 &> /dev/null; then
  echo "Chyba: python3 neni nainstalovan."
  exit 1
fi

mkdir -p banky blog
rm -f blog/mbank.html banky/index.html

python3 - << 'EOF'
import json
import os

with open("data.json", "r", encoding="utf-8") as f:
    data = json.load(f)

referrals = {}
if os.path.exists("referrals.json"):
    with open("referrals.json", "r", encoding="utf-8") as rf:
        referrals = json.load(rf)

campaigns = [c for c in data.get("campaigns", []) if c.get("active")]
for c in campaigns:
    ref_info = referrals.get(c["id"], {})
    if isinstance(ref_info, dict):
        if ref_info.get("url"):
            c["affiliateUrl"] = ref_info["url"]
        c["promoCode"] = ref_info.get("promoCode", "")
    elif isinstance(ref_info, str) and ref_info:
        c["affiliateUrl"] = ref_info
        c["promoCode"] = ""

guides = data.get("guides", [])
faqs = data.get("faqs", [])
expired = data.get("expiredCampaigns", [])
history = data.get("bonusHistory", {})
last_updated = data.get("lastUpdated", "29. 10. 2026")
total_bonus = data.get("totalPossibleBonus", "26 200 Kč")

def render_logo(b):
    if b.get("imageWebp") and b.get("imagePng"):
        return f"""<picture class="bank-logo-pic">
          <source srcset="{b['imageWebp']}" type="image/webp">
          <img src="{b['imagePng']}" alt="{b['name']}" class="bank-logo" width="56" height="56" loading="lazy">
        </picture>"""
    short = b["name"].split(" ")[0]
    return f'<div class="bank-logo-fallback" style="background:{b["brandColor"]};color:{b["brandTextColor"]};">{short}</div>'

def render_promo_box(b):
    code = b.get("promoCode", "")
    if not code:
        return ""
    return f"""<div class="promo-copy-box" data-promo="{code}" data-bank="{b['name']}" title="Kliknutím zkopírujete promo kód">
        <span class="promo-copy-text">Promo kód: <code>{code}</code></span>
        <button type="button" class="promo-copy-btn">📋 Kopírovat kód</button>
      </div>"""

def render_bank_card(b):
    reqs = "".join([f"<li>{r}</li>" for r in b.get("requirements", [])])
    badge_html = f'<div class="card-badge {b.get("badgeClass", "badge-fast")}">{b["badge"]}</div>' if b.get("badge") else ""
    promo_html = render_promo_box(b)
    filter_tags = b.get("filterTags", "all")
    promo_attrs = f'data-promo="{b["promoCode"]}" data-bank="{b["name"]}"' if b.get("promoCode") else ""
    cta_label = f"Zkopírovat kód & Získat bonus" if b.get("promoCode") else "Získat bonus"

    return f"""<article class="bank-card" data-tags="{filter_tags}">
      {badge_html}
      <div class="card-header">
        {render_logo(b)}
        <div>
          <h3><a href="/banky/{b['slugBank']}" style="color:inherit;">{b["name"]}</a></h3>
          <p class="account-type">{b["accountName"]}</p>
        </div>
      </div>
      <div class="bonus-box">
        <div class="bonus-row-validity">
          <span>Platnost akce</span>
          <strong>{b["validUntil"]}</strong>
        </div>
        <div class="bonus-row-main">
          <span class="bonus-label">Výše bonusu</span>
          <strong class="bonus-value">{b["bonusText"]}</strong>
        </div>
      </div>
      <div class="conditions-title">Podmínky pro získání</div>
      <ul class="req-list">{reqs}</ul>
      {promo_html}
      <div class="card-actions" style="margin-top:auto;padding-top:10px;">
        <a href="{b["affiliateUrl"]}" target="_blank" rel="noopener" class="btn btn-primary" {promo_attrs}>{cta_label}</a>
        <a href="/banky/{b["slugBank"]}" class="btn btn-secondary">Podrobnosti</a>
      </div>
      <div class="card-links">
        <a href="{b["termsUrl"]}" target="_blank" rel="noopener">Oficiální podmínky banky</a>
        <a href="/banky/{b["slugBank"]}">Postup krok za krokem</a>
      </div>
    </article>"""

def render_bonus_chart(history_data):
    periods = history_data.get("periods", [])
    series_list = history_data.get("series", [])
    if not periods or not series_list:
        return ""

    width = 960
    height = 420
    pad_left = 78
    pad_right = 36
    pad_top = 28
    pad_bottom = 48
    plot_w = width - pad_left - pad_right
    plot_h = height - pad_top - pad_bottom
    max_val = 6000

    def get_x(idx):
        if len(periods) <= 1:
            return pad_left
        return round(pad_left + (idx / (len(periods) - 1)) * plot_w, 1)

    def get_y(val):
        return round(pad_top + plot_h - (min(val, max_val) / max_val) * plot_h, 1)

    grid_lines = []
    for y_val in [0, 1000, 2000, 3000, 4000, 5000, 6000]:
        y_pos = get_y(y_val)
        label = f"{y_val:,} Kč".replace(",", " ")
        grid_lines.append(
            f'<line x1="{pad_left}" y1="{y_pos}" x2="{width - pad_right}" y2="{y_pos}" stroke="#e5e7eb" stroke-dasharray="4 4" stroke-width="1"/>'
            f'<text x="{pad_left - 12}" y="{y_pos + 5}" text-anchor="end" fill="#6b7280" font-size="13" font-family="Inter, sans-serif">{label}</text>'
        )

    x_labels = []
    for i, p in enumerate(periods):
        x_pos = get_x(i)
        x_labels.append(
            f'<line x1="{x_pos}" y1="{pad_top}" x2="{x_pos}" y2="{height - pad_bottom}" stroke="#f3f4f6" stroke-width="1"/>'
            f'<text x="{x_pos}" y="{height - 14}" text-anchor="middle" fill="#374151" font-weight="600" font-size="13" font-family="Inter, sans-serif">{p}</text>'
        )

    svg_series = []
    legend_buttons = []
    for s in series_list:
        s_id = s["id"]
        s_name = s["name"]
        s_color = s["color"]
        vals = s["values"]

        pts = [f"{get_x(i)},{get_y(v)}" for i, v in enumerate(vals)]
        polyline = f'<polyline class="chart-line" data-series="{s_id}" points="{" ".join(pts)}" stroke="{s_color}"/>'

        circles = []
        for i, v in enumerate(vals):
            cx = get_x(i)
            cy = get_y(v)
            val_fmt = f"{v:,} Kč".replace(",", " ")
            circles.append(
                f'<circle class="chart-point" data-series="{s_id}" cx="{cx}" cy="{cy}" r="5" fill="{s_color}" stroke="#ffffff" stroke-width="2" '
                f'data-bank="{s_name}" data-year="{periods[i]}" data-val="{val_fmt}"/>'
            )

        svg_series.append(f'<g class="chart-group" data-series="{s_id}">{polyline}{"".join(circles)}</g>')
        legend_buttons.append(
            f'<button type="button" class="legend-btn" data-toggle-series="{s_id}">'
            f'<span class="legend-dot" style="background:{s_color};"></span>{s_name}'
            f'</button>'
        )

    chart_js = """
    <script>
    (function() {
      const buttons = document.querySelectorAll('[data-toggle-series]');
      const tooltip = document.getElementById('chart-tooltip');

      buttons.forEach(btn => {
        btn.addEventListener('click', () => {
          btn.classList.toggle('inactive');
          const id = btn.getAttribute('data-toggle-series');
          const group = document.querySelector('.chart-group[data-series="' + id + '"]');
          if (group) {
            group.style.opacity = btn.classList.contains('inactive') ? '0.08' : '1';
            group.style.pointerEvents = btn.classList.contains('inactive') ? 'none' : 'auto';
          }
        });
      });

      document.querySelectorAll('.chart-point').forEach(pt => {
        pt.addEventListener('mouseenter', () => {
          const bank = pt.getAttribute('data-bank');
          const year = pt.getAttribute('data-year');
          const val = pt.getAttribute('data-val');
          tooltip.innerHTML = '<strong>' + bank + ' (' + year + ')</strong><br>Maximální bonus: ' + val;
          tooltip.style.opacity = '1';
        });
        pt.addEventListener('mousemove', (e) => {
          tooltip.style.left = (e.clientX + 14) + 'px';
          tooltip.style.top = (e.clientY - 36) + 'px';
        });
        pt.addEventListener('mouseleave', () => {
          tooltip.style.opacity = '0';
        });
      });
    })();
    </script>
    """

    return f"""
    <div class="chart-card">
      <div class="chart-legend" aria-label="Filtr bank v grafu">
        {"".join(legend_buttons)}
      </div>
      <div class="chart-svg-wrapper">
        <svg class="bonus-chart-svg" viewBox="0 0 {width} {height}" role="img" aria-label="Graf vývoje bankovních bonusů v letech 2019 až 2026">
          {"".join(grid_lines)}
          {"".join(x_labels)}
          {"".join(svg_series)}
        </svg>
      </div>
      <div id="chart-tooltip" class="chart-tooltip"></div>
      <div class="chart-footer-note">
        <span>Kliknutím na název banky v legendě lze křivku v grafu skrýt nebo zobrazit. Najetím myší na bod zobrazíte přesnou částku.</span>
        <a href="/expirovane-kampane.html">Zobrazit kompletní archiv 30+ kampaní</a>
      </div>
    </div>
    {chart_js}
    """

def wrap_layout(title, description, canonical_path, active_nav, body_html, schema_json="", body_class="", sticky_cta_html=""):
    nav_home = 'class="active"' if active_nav == "home" else ""
    nav_blog = 'class="active"' if active_nav == "blog" else ""
    nav_exp = 'class="active"' if active_nav == "exp" else ""
    schema_tag = f'<script type="application/ld+json">{schema_json}</script>' if schema_json else ""
    canonical_url = f"https://bankovnibonusy.cz{canonical_path}"
    body_attr = f' class="{body_class}"' if body_class else ""

    global_js = """
  <div id="copy-toast" class="copy-toast" role="status" aria-live="polite"></div>
  <script>
  (function() {
    function copyPromo(code, bankName) {
      if (!code || !navigator.clipboard) return;
      navigator.clipboard.writeText(code).then(function() {
        var toast = document.getElementById('copy-toast');
        if (toast) {
          toast.innerHTML = '✅ Promo kód <strong>' + code + '</strong> zkopírován do schránky! Vložte jej v žádosti u ' + bankName + '.';
          toast.classList.add('show');
          setTimeout(function() { toast.classList.remove('show'); }, 4200);
        }
      }).catch(function() {});
    }

    document.querySelectorAll('[data-promo]').forEach(function(el) {
      el.addEventListener('click', function() {
        copyPromo(el.getAttribute('data-promo'), el.getAttribute('data-bank') || 'banky');
      });
    });

    var filterBtns = document.querySelectorAll('[data-filter]');
    if (filterBtns.length > 0) {
      filterBtns.forEach(function(btn) {
        btn.addEventListener('click', function() {
          filterBtns.forEach(function(b) { b.classList.remove('active'); });
          btn.classList.add('active');
          var tag = btn.getAttribute('data-filter');
          document.querySelectorAll('.bank-card[data-tags]').forEach(function(card) {
            var tags = (card.getAttribute('data-tags') || '').split(' ');
            card.style.display = (tag === 'all' || tags.indexOf(tag) !== -1) ? 'flex' : 'none';
          });
        });
      });
    }
  })();
  </script>"""

    return f"""<!DOCTYPE html>
<html lang="cs">
<head>
  <meta charset="UTF-8">
  <meta name="viewport" content="width=device-width, initial-scale=1.0">
  <title>{title}</title>
  <meta name="description" content="{description}">
  <link rel="canonical" href="{canonical_url}">
  <meta property="og:type" content="website">
  <meta property="og:url" content="{canonical_url}">
  <meta property="og:title" content="{title}">
  <meta property="og:description" content="{description}">
  <meta property="og:image" content="https://bankovnibonusy.cz/images/bonusOG.jpg">
  <link rel="stylesheet" href="/style.css">
  {schema_tag}
</head>
<body{body_attr}>
  <header class="site-header">
    <div class="container header-inner">
      <a href="/" class="logo">Bankovní<span>Bonusy.cz</span></a>
      <nav class="main-nav" aria-label="Hlavní navigace">
        <a href="/" {nav_home}>Přehled bonusů</a>
        <a href="/blog/" {nav_blog}>Návody a články</a>
        <a href="/expirovane-kampane.html" {nav_exp}>Archiv akcí</a>
      </nav>
    </div>
  </header>

  <main class="container">
    {body_html}
  </main>

  <footer class="site-footer">
    <div class="container footer-inner">
      <div>
        <strong>BankovníBonusy.cz</strong>
        <p style="margin-top:4px;color:#94a3b8;">Nezávislé srovnání finančních odměn za založení běžného účtu a doporučení v ČR.</p>
      </div>
      <div class="footer-links">
        <a href="/">Přehled bonusů</a>
        <a href="/blog/">Návody a články</a>
        <a href="/expirovane-kampane.html">Archiv kampaní</a>
      </div>
    </div>
  </footer>
  {sticky_cta_html}
  {global_js}
</body>
</html>"""

# 1. Generování index.html
cards_html = "".join([render_bank_card(b) for b in campaigns])
chart_html = render_bonus_chart(history)

faq_html = "".join([f"""<div class="faq-item">
  <h3>{q['question']}</h3>
  <p>{q['answer']}</p>
</div>""" for q in faqs])

faq_schema = json.dumps({
  "@context": "https://schema.org",
  "@type": "FAQPage",
  "mainEntity": [{
    "@type": "Question",
    "name": q["question"],
    "acceptedAnswer": {"@type": "Answer", "text": q["answer"]}
  } for q in faqs]
}, ensure_ascii=False)

# Above-the-fold Quick Comparison Table on Homepage for Desktop & Mobile Skimmers
quick_rows = []
for b in campaigns:
    p_attr = f'data-promo="{b["promoCode"]}" data-bank="{b["name"]}"' if b.get("promoCode") else ""
    code_Info = f'Kód: <code>{b["promoCode"]}</code>' if b.get("promoCode") else "Přes akční odkaz"
    quick_rows.append(f"""<tr>
      <td><strong><a href="/banky/{b['slugBank']}">{b["name"]}</a></strong><br><small style="color:#6b7280;">{b["accountName"]}</small></td>
      <td class="text-accent"><strong>{b["bonusText"]}</strong></td>
      <td>{b["requirements"][-1]}</td>
      <td>{code_Info}</td>
      <td><a href="{b["affiliateUrl"]}" target="_blank" rel="noopener" class="btn btn-primary" style="padding:8px 14px;font-size:0.9rem;" {p_attr}>Získat bonus</a></td>
    </tr>""")

index_body = f"""
<section class="hero">
  <span class="hero-meta">Aktualizováno {last_updated} • Ověřené akce a promo kódy</span>
  <h1>Které banky dávají peníze za založení účtu v roce 2026? (Až {total_bonus})</h1>
  <p>Kompletní srovnání 10 českých bank, které vyplácejí finanční odměnu za založení běžného účtu online přes BankID. Všechny uvedené účty mají založení i vedení za 0 Kč. Pro aktivaci bonusu klikněte na tlačítko u vybrané banky (promo kód se vám zkopíruje automaticky).</p>
</section>

<div class="filter-bar" role="region" aria-label="Filtrování bankovních bonusů">
  <button type="button" class="filter-btn active" data-filter="all">Všechny bonusy ({len(campaigns)})</button>
  <button type="button" class="filter-btn" data-filter="fast">⚡ Rychlé peníze & snadné podmínky (5)</button>
  <button type="button" class="filter-btn" data-filter="no-income">✅ Bez zasílání výplaty (8)</button>
  <button type="button" class="filter-btn" data-filter="top-bonus">💰 Nejvyšší odměny 3 000 – 6 000 Kč (6)</button>
</div>

<section aria-label="Aktuální bankovní bonusy">
  <div class="cards-grid">{cards_html}</div>
</section>

<section aria-label="Rychlá srovnávací tabulka bankovních bonusů">
  <div class="section-header">
    <h2>Rychlé srovnání: U jaké banky dostanu peníze za založení účtu?</h2>
    <p>Přehledná tabulka všech aktivních odměn, požadavků na platby kartou a nutných promo kódů pro rok 2026.</p>
  </div>
  <div class="table-wrapper">
    <table class="comparison-table">
      <thead>
        <tr>
          <th>Banka a účet</th>
          <th>Výše bonusu</th>
          <th>Hlavní podmínka</th>
          <th>Aktivace / Kód</th>
          <th>Akce</th>
        </tr>
      </thead>
      <tbody>
        {"".join(quick_rows)}
      </tbody>
    </table>
  </div>
</section>

<section aria-label="Vývoj bankovních bonusů v čase">
  <div class="section-header">
    <h2>Vývoj výše bankovních bonusů v ČR (2019–2026)</h2>
    <p>Historické srovnání maximálních uvítacích odměn jednotlivých bank. Barva každé křivky odpovídá příslušné bance.</p>
  </div>
  {chart_html}
</section>

<section class="faq-section">
  <div class="section-header">
    <h2>Často kladené dotazy (FAQ)</h2>
  </div>
  {faq_html}
</section>
"""

with open("index.html", "w", encoding="utf-8") as f:
    f.write(wrap_layout(
        f"Které banky dávají peníze za založení účtu 2026? [Přehled až {total_bonus} ihned]",
        "Srovnání 10 bank, které vyplácejí peníze zdarma za založení účtu online (2026). Získejte 500 Kč až 6 000 Kč bez poplatků a bez změny výplaty. Funkční promo kódy uvnitř.",
        "/", "home", index_body, faq_schema
    ))

# 2. Generování detailů bank (/banky/*.html) a recenzí (/blog/banka-*.html)
# Top 4 sidebar links always point to your 4 direct MGM money-makers
top_sidebar_links = "".join([
    f'<li><a href="/banky/{x["slugBank"]}"><strong>{x["name"]}</strong> – {x["bonusText"]}</a></li>'
    for x in campaigns[:4]
])

# Quick Picks banner injected above the fold into every blog guide
quick_picks_html = f"""<div class="quick-picks-banner">
  <span class="quick-picks-title">⚡ Rychlá volba: 4 nejjednodušší bonusy bez zasílání výplaty (8 700 Kč celkem)</span>
  <div class="quick-picks-grid">
    <div class="quick-pick-item">
      <strong>1. Raiffeisenbank</strong>
      <span class="qp-bonus">Až 6 000 Kč (nebo 3 000 Kč hotově)</span>
      <small style="color:#4b5563;">10 plateb kartou/měs. • 0 Kč příjem</small>
      <a href="{campaigns[0]['affiliateUrl']}" target="_blank" rel="noopener" class="btn btn-primary" style="padding:8px 12px;font-size:0.86rem;margin-top:auto;">Aktivovat bonus →</a>
    </div>
    <div class="quick-pick-item">
      <strong>2. Air Bank</strong>
      <span class="qp-bonus">500 Kč (+ 300 Kč/měs. s O2)</span>
      <small style="color:#4b5563;">5 plateb kartou • Nutná registrace čísla</small>
      <a href="{campaigns[1]['affiliateUrl']}" target="_blank" rel="noopener" class="btn btn-primary" style="padding:8px 12px;font-size:0.86rem;margin-top:auto;">Registrovat číslo →</a>
    </div>
    <div class="quick-pick-item">
      <strong>3. Česká spořitelna</strong>
      <span class="qp-bonus">1 200 Kč (3× 400 Kč)</span>
      <small style="color:#4b5563;">4 platby kartou/měs. • Kód RGN552X</small>
      <a href="{campaigns[2]['affiliateUrl']}" target="_blank" rel="noopener" class="btn btn-primary" style="padding:8px 12px;font-size:0.86rem;margin-top:auto;" data-promo="{campaigns[2]['promoCode']}" data-bank="Česká spořitelna">Zkopírovat kód & Otevřít →</a>
    </div>
    <div class="quick-pick-item">
      <strong>4. mBank</strong>
      <span class="qp-bonus">1 000 Kč (10× 100 Kč)</span>
      <small style="color:#4b5563;">10 plateb mobilem • Kód martinv9748</small>
      <a href="{campaigns[3]['affiliateUrl']}" target="_blank" rel="noopener" class="btn btn-primary" style="padding:8px 12px;font-size:0.86rem;margin-top:auto;" data-promo="{campaigns[3]['promoCode']}" data-bank="mBank">Zkopírovat kód & Otevřít →</a>
    </div>
  </div>
</div>"""

for b in campaigns:
    reqs = "".join([f"<li>{r}</li>" for r in b["requirements"]])
    steps = "".join([f"<li>{s}</li>" for s in b["steps"]])
    ref_link = f'<p style="margin-top:8px;"><a href="{b["referralTermsUrl"]}" target="_blank" rel="noopener">Podmínky programu doporučení / dětských účtů</a></p>' if b.get("referralTermsUrl") else ""
    promo_box = render_promo_box(b)
    promo_attrs = f'data-promo="{b["promoCode"]}" data-bank="{b["name"]}"' if b.get("promoCode") else ""
    cta_btn_text = f"Zkopírovat kód & Získat {b['bonusText']}" if b.get("promoCode") else f"Získat bonus u {b['name']}"

    # Product + AggregateRating + FAQ JSON-LD Schema for rich snippets in Google SERP
    bank_schema = json.dumps({
      "@context": "https://schema.org",
      "@type": "FinancialProduct",
      "name": f"{b['name']} – {b['accountName']} s bonusem {b['bonusText']}",
      "description": b.get("seoMeta", b["shortDescription"]),
      "brand": {"@type": "Brand", "name": b["name"]},
      "offers": {
        "@type": "Offer",
        "price": "0",
        "priceCurrency": "CZK",
        "description": f"Vedení účtu zdarma + uvítací bonus {b['bonusText']}"
      },
      "aggregateRating": {
        "@type": "AggregateRating",
        "ratingValue": b.get("ratingValue", "4.8"),
        "bestRating": "5",
        "ratingCount": b.get("reviewCount", "120")
      }
    }, ensure_ascii=False)

    sticky_cta = f"""<div class="sticky-mobile-cta">
      <div>
        <strong style="font-size:0.95rem;color:#0f2942;display:block;">{b["name"]}</strong>
        <span style="font-size:0.85rem;color:#166534;font-weight:700;">Bonus {b["bonusText"]}</span>
      </div>
      <a href="{b["affiliateUrl"]}" target="_blank" rel="noopener" class="btn btn-primary" style="flex:0 1 auto;padding:10px 16px;font-size:0.9rem;" {promo_attrs}>{cta_btn_text}</a>
    </div>"""

    for page_type in ["bank", "blog"]:
        is_blog = (page_type == "blog")
        # CRITICAL CANNIBALIZATION FIX: Both /banky/X.html and /blog/banka-X.html canonicalize to /banky/X.html
        canonical_slug = f"/banky/{b['slugBank']}"
        file_path = os.path.join("blog", b["slugBlog"]) if is_blog else os.path.join("banky", b["slugBank"])
        h1_title = b["blogTitle"] if is_blog else b.get("seoTitle", f"{b['name']} – Bonus {b['bonusText']}")
        page_title = f"{h1_title} | Bankovní Bonusy"
        meta_desc = b.get("seoMeta", b["blogPerex"] if is_blog else b["shortDescription"])
        breadcrumb_parent = '<a href="/blog/">Návody a články</a>' if is_blog else '<a href="/">Přehled bonusů</a>'

        detail_body = f"""
        <nav class="breadcrumbs">
          <a href="/">Domů</a> / 
          {breadcrumb_parent} / 
          <span>{b["name"]}</span>
        </nav>
        <div class="detail-hero">
          <div class="detail-header">
            {render_logo(b)}
            <div>
              <span class="hero-meta" style="margin-bottom:4px;">Platnost akce: {b["validUntil"]} • Hodnocení {b.get("ratingValue", "4.8")}/5 ★</span>
              <h1>{h1_title}</h1>
            </div>
          </div>
          <div class="detail-cta-bar">
            <div style="flex:1;min-width:260px;">
              <strong style="font-size:1.2rem;color:#166534;">Výše bonusu: {b["bonusText"]} (vedení účtu za 0 Kč)</strong>
              <p style="color:#4b5563;margin-top:4px;">Pro aktivaci odměny otevřete žádost přes akční tlačítko. {("Promo kód se při kliknutí automaticky zkopíruje do schránky." if b.get("promoCode") else "")}</p>
              <div style="margin-top:10px;max-width:360px;">{promo_box}</div>
            </div>
            <div class="cta-buttons">
              <a href="{b["affiliateUrl"]}" target="_blank" rel="noopener" class="btn btn-primary" {promo_attrs}>{cta_btn_text}</a>
              <a href="{b["termsUrl"]}" target="_blank" rel="noopener" class="btn btn-secondary">Oficiální podmínky (PDF/Web)</a>
            </div>
          </div>
        </div>

        <div class="detail-grid">
          <article class="detail-main">
            <h2>Podrobné informace a hodnocení nabídky ({last_updated})</h2>
            <p>{b["shortDescription"]}</p>
            {b["blogContent"]}
            <h2>Postup krok za krokem: Jak získat bonus</h2>
            <ol>{steps}</ol>
            <div class="internal-callout">
              <strong>Tip pro maximální výdělek:</strong> Přečtěte si také náš přehled <a href="/blog/penize-za-zalozeni-uctu-ihned-bez-vkladu.html">Které banky vyplácejí peníze ihned a bez vkladu</a> nebo <a href="/blog/jak-ziskat-bonus.html">Jak zkombinovat bankovní bonusy na maximum (až {total_bonus})</a>.
            </div>
          </article>
          <aside class="detail-sidebar">
            <div class="sidebar-box">
              <h3>Základní podmínky</h3>
              <ul class="req-list">{reqs}</ul>
              {promo_box}
              <hr style="margin:20px 0;border:0;border-top:1px solid #e5e7eb;">
              <p style="font-size:0.95rem;color:#374151;"><strong>Doplňkové akce:</strong><br>{b["specialBonus"]}</p>
              <p style="margin-top:12px;"><a href="{b["termsUrl"]}" target="_blank" rel="noopener">Oficiální podmínky akce</a></p>
              {ref_link}
              <a href="{b["affiliateUrl"]}" target="_blank" rel="noopener" class="btn btn-primary" style="width:100%;margin-top:18px;" {promo_attrs}>{cta_btn_text}</a>
              <hr style="margin:24px 0;border:0;border-top:1px solid #e5e7eb;">
              <h3>Nejrychlejší bonusy bez výplaty</h3>
              <ul class="req-list" style="margin-bottom:0;">{top_sidebar_links}</ul>
            </div>
          </aside>
        </div>
        """
        with open(file_path, "w", encoding="utf-8") as f:
            f.write(wrap_layout(
                page_title, meta_desc, canonical_slug,
                "blog" if is_blog else "home", detail_body,
                bank_schema, "has-sticky-cta", sticky_cta
            ))

# 3. Generování tematických průvodců (/blog/*.html)
for g in guides:
    file_path = os.path.join("blog", g["slug"])
    takeaways = "".join([f"<li>{t}</li>" for t in g.get("keyTakeaways", [])])
    related_guides = "".join([
        f'<li><a href="/blog/{rg["slug"]}">{rg["title"]}</a></li>'
        for rg in guides if rg["slug"] != g["slug"]
    ][:6])

    article_schema = json.dumps({
      "@context": "https://schema.org",
      "@type": "Article",
      "headline": g["title"],
      "description": g["metaDescription"],
      "datePublished": "2026-10-15",
      "dateModified": "2026-10-29",
      "author": {"@type": "Organization", "name": "BankovníBonusy.cz"}
    }, ensure_ascii=False)

    guide_body = f"""
    <nav class="breadcrumbs"><a href="/">Domů</a> / <a href="/blog/">Návody a články</a> / <span>{g["category"]}</span></nav>
    <div class="detail-grid">
      <article class="detail-main">
        <div class="blog-card-meta">
          <span>{g["category"]} • Aktualizováno {last_updated}</span>
          <span>{g["readingTime"]}</span>
        </div>
        <h1 style="font-size:2rem;color:#0f2942;line-height:1.25;margin-bottom:16px;">{g["title"]}</h1>
        <p style="font-size:1.15rem;color:#374151;margin-bottom:24px;">{g["perex"]}</p>
        {quick_picks_html}
        <div class="bonus-box" style="margin-bottom:28px;">
          <span class="bonus-label" style="display:block;margin-bottom:6px;">Hlavní body článku</span>
          <ul class="req-list" style="margin-bottom:0;">{takeaways}</ul>
        </div>
        {g["content"]}
        <hr style="margin:32px 0;border:0;border-top:1px solid #e5e7eb;">
        <h3>Další praktické návody a srovnání</h3>
        <ul>{related_guides}</ul>
      </article>
      <aside class="detail-sidebar">
        <div class="sidebar-box">
          <h3>Nejvyšší bankovní bonusy</h3>
          <p style="font-size:0.95rem;color:#4b5563;margin-bottom:16px;">Aktuálně nejvýhodnější odměny za založení a doporučení účtu:</p>
          <ul class="req-list">{top_sidebar_links}</ul>
          <a href="/" class="btn btn-primary" style="width:100%;margin-top:8px;">Zobrazit přehled všech 10 bank</a>
        </div>
      </aside>
    </div>
    """
    with open(file_path, "w", encoding="utf-8") as f:
        f.write(wrap_layout(f"{g['title']} | Bankovní Bonusy", g["metaDescription"], f"/blog/{g['slug']}", "blog", guide_body, article_schema))

# 4. Generování /blog/index.html
guides_cards = "".join([f"""<article class="blog-card">
  <div class="blog-card-meta"><span>{g["category"]}</span><span>{g["readingTime"]}</span></div>
  <h3><a href="/blog/{g["slug"]}">{g["title"]}</a></h3>
  <p class="card-desc">{g["perex"]}</p>
  <a href="/blog/{g["slug"]}" class="btn btn-secondary">Přečíst článek</a>
</article>""" for g in guides])

bank_blog_cards = "".join([f"""<article class="blog-card">
  <div class="blog-card-meta"><span>{b["name"]}</span><strong>Odměna {b["bonusText"]}</strong></div>
  <h3><a href="/banky/{b["slugBank"]}">{b["blogTitle"]}</a></h3>
  <p class="card-desc">{b["blogPerex"]}</p>
  <div class="card-actions">
    <a href="/banky/{b["slugBank"]}" class="btn btn-secondary">Přečíst recenzi</a>
    <a href="{b["affiliateUrl"]}" target="_blank" rel="noopener" class="btn btn-primary">Získat bonus</a>
  </div>
</article>""" for b in campaigns])

blog_index_body = f"""
<nav class="breadcrumbs"><a href="/">Domů</a> / <span>Návody a články</span></nav>
<section class="hero" style="padding-top:16px;">
  <h1>Návody, strategie a podrobné recenze bankovních bonusů (2026)</h1>
  <p>Praktické informace o tom, které banky vyplácejí peníze ihned bez vkladu, jak splnit podmínky obratu a plateb kartou a jak fungují programy doporučení.</p>
</section>
<div class="section-header">
  <h2>Tematické návody a tipy ({len(guides)} článků)</h2>
</div>
<div class="cards-grid">{guides_cards}</div>
<div class="section-header">
  <h2>Podrobné rozbory jednotlivých bank</h2>
</div>
<div class="cards-grid">{bank_blog_cards}</div>
"""
with open("blog/index.html", "w", encoding="utf-8") as f:
    f.write(wrap_layout(
        "Návody a články: Jak získat peníze za založení účtu 2026 | Bankovní Bonusy",
        "Praktický průvodce bankovními bonusy v ČR. Které banky dávají peníze ihned bez vkladu, jak fungují bonusy za doporučení, dětské, studentské a OSVČ účty.",
        "/blog/", "blog", blog_index_body
    ))

# 5. Generování /expirovane-kampane.html
exp_items = "".join([f"""<div class="expired-item">
  <div>
    <h3 style="font-size:1.15rem;color:#0f2942;margin-bottom:4px;">{e["name"]}</h3>
    <p style="color:#4b5563;font-size:0.98rem;">{e["note"]}</p>
  </div>
  <div style="text-align:right;min-width:160px;">
    <strong style="font-size:1.2rem;color:#6b7280;">{e["bonusText"]}</strong><br>
    <span style="color:#6b7280;font-size:0.88rem;">Ukončeno: {e["ended"]}</span>
  </div>
</div>""" for e in expired])

exp_body = f"""
<nav class="breadcrumbs"><a href="/">Domů</a> / <span>Archiv ukončených akcí</span></nav>
<section class="hero" style="padding-top:16px;">
  <h1>Archiv a vývoj bankovních bonusů v ČR (2019–2026)</h1>
  <p>Kompletní historický přehled dřívějších kampaní českých bank a graf vývoje odměn za založení účtu v čase.</p>
</section>
<section aria-label="Graf vývoje bonusů">
  {chart_html}
</section>
<section style="margin-bottom:64px;">
  <div class="section-header">
    <h2>Seznam ukončených kampaní ({len(expired)} archivních akcí)</h2>
  </div>
  {exp_items}
</section>
"""
with open("expirovane-kampane.html", "w", encoding="utf-8") as f:
    f.write(wrap_layout(
        "Archiv a historie bankovních bonusů v ČR (2019–2026) | Bankovní Bonusy",
        "Kompletní přehled historických a expirovaných kampaní českých bank za založení účtu včetně grafu vývoje odměn od roku 2019.",
        "/expirovane-kampane.html", "exp", exp_body
    ))

# 6. Generování sitemap.xml (Only canonical URLs! Removes duplicate /blog/banka-*.html from sitemap to consolidate SEO authority)
sitemap_urls = [
    ("https://bankovnibonusy.cz/", "1.0"),
    ("https://bankovnibonusy.cz/blog/", "0.9"),
    ("https://bankovnibonusy.cz/expirovane-kampane.html", "0.7"),
]
for g in guides:
    sitemap_urls.append((f"https://bankovnibonusy.cz/blog/{g['slug']}", "0.9"))
for b in campaigns:
    sitemap_urls.append((f"https://bankovnibonusy.cz/banky/{b['slugBank']}", "0.9"))

sitemap_xml = '<?xml version="1.0" encoding="UTF-8"?>\n<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">\n'
for url, prio in sitemap_urls:
    sitemap_xml += f"  <url><loc>{url}</loc><lastmod>2026-10-29</lastmod><priority>{prio}</priority></url>\n"
sitemap_xml += "</urlset>\n"

with open("sitemap.xml", "w", encoding="utf-8") as f:
    f.write(sitemap_xml)

print("Generovani kompletniho webu (CRO + SEO 2026) uspesne dokonceno.")
EOF
