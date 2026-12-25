// Enhance the HTML produced by mdBook. Never replace the chapter or its links.
(() => {
  document.querySelector('.guide-list').classList.add('ready');
  const main = document.querySelector('main');
  const outline = document.querySelector('.local');
  const headings = [...main.querySelectorAll('h2[id],h3[id]')];
  if (headings.length && !location.pathname.endsWith('/print.html')) {
    const title = document.createElement('b');
    title.textContent = 'On this page';
    outline.append(title);
    const compact = document.createElement('details');
    compact.className = 'compact';
    compact.innerHTML = '<summary>On this page</summary>';
    const links = headings.map(h => {
      const a = document.createElement('a');
      a.className = 'level-' + h.tagName;
      a.href = '#' + h.id;
      a.textContent = h.textContent;
      outline.append(a);
      compact.append(a.cloneNode(true));
      return a;
    });
    main.querySelector('h1')?.after(compact);
    compact.addEventListener('click', event => {
      if (event.target.closest('a')) compact.open = false;
    });

    let current;
    function mark() {
      // Legacy fragments point to an empty anchor just before the renamed heading.
      const anchor = document.getElementById(location.hash.slice(1));
      const target = anchor?.matches('a[id]:empty')
        ? anchor.closest('p')?.nextElementSibling : anchor;
      const atEnd = window.scrollY + innerHeight >= document.documentElement.scrollHeight - 2;
      const active = atEnd && headings.includes(target) && target.getBoundingClientRect().top >= 68
        ? target : headings.filter(h => h.getBoundingClientRect().top < 130).at(-1) || headings[0];
      if (active === current) return;
      current = active;
      const link = links[headings.indexOf(active)];
      outline.querySelector('[aria-current]')?.removeAttribute('aria-current');
      link.setAttribute('aria-current', 'location');
      const y = link.getBoundingClientRect().top - outline.getBoundingClientRect().top;
      if (y < 0 || y + link.offsetHeight > outline.clientHeight) {
        outline.scrollTop += y - outline.clientHeight / 2;
      }
    }
    window.addEventListener('scroll', mark, {passive:true});
    window.addEventListener('hashchange', mark);
    window.addEventListener('load', mark);
    mark();
  }

  const resize = new ResizeObserver(entries => {
    for (const {target} of entries) {
      target.parentElement.classList.toggle('overflowing', target.scrollWidth > target.clientWidth);
    }
  });
  for (const code of main.querySelectorAll('pre > code')) {
    const lang = [...code.classList].find(c => c.startsWith('language-'))?.slice(9).toLowerCase();
    const labels = {shell:'Shell', sh:'Shell', bash:'Bash', powershell:'PowerShell', yaml:'YAML', json:'JSON'};
    code.parentElement.dataset.language = labels[lang] || lang || (/^helmsman /m.test(code.textContent) ? 'Shell' : 'Text');
    resize.observe(code);
  }

  // Keep inline images, existing links and hand-written figures intact.
  for (const img of main.querySelectorAll('img')) {
    const p = img.parentElement;
    const standalone = p.matches('p') && p.childElementCount === 1 && !p.textContent.trim();
    if (p !== main && !standalone && !p.matches('li,p')) continue;
    if (p.closest('a,figure,label')) continue;
    const figure = document.createElement(p.matches('p') && !standalone ? 'span' : 'figure');
    figure.className = 'illustration';
    const link = document.createElement('a');
    link.href = img.src;
    link.title = 'View full size';
    const caption = document.createElement(figure.matches('figure') ? 'figcaption' : 'span');
    caption.className = 'caption';
    if (img.alt && !/^image-\d+/i.test(img.alt)) caption.append(img.alt);
    const full = document.createElement('a');
    if (caption.hasChildNodes()) full.className = 'full-link';
    full.href = img.src;
    full.textContent = 'View full size';
    caption.append(full);
    (standalone ? p : img).replaceWith(figure);
    link.append(img);
    figure.append(link,caption);
  }

  const sidebar = document.querySelector('#mdbook-sidebar');
  const toggle = document.querySelector('#mdbook-sidebar-toggle');
  const check = document.querySelector('#mdbook-sidebar-toggle-anchor');
  const narrow = matchMedia('(max-width:900px)');
  const active = sidebar.querySelector('a.active');
  active?.setAttribute('aria-current','page');
  function setOpen(open) {
    check.checked = open;
    sidebar.style.display = '';
    check.dispatchEvent(new Event('change'));
  }
  narrow.addEventListener('change', () => setOpen(!narrow.matches));
  check.addEventListener('change', () => {
    if (!narrow.matches) return;
    (check.checked ? active || sidebar.querySelector('a') : toggle)?.focus({preventScroll:true});
    if (check.checked && active) sidebar.scrollTop = Math.max(0, active.offsetTop - sidebar.clientHeight / 2);
  });
  toggle.tabIndex = 0;
  toggle.setAttribute('role','button');
  toggle.addEventListener('keydown', e => {
    if (e.key === 'Enter' || e.key === ' ') { e.preventDefault(); toggle.click(); }
  });
  document.addEventListener('click', e => {
    if (narrow.matches && check.checked && e.target !== check && !sidebar.contains(e.target) && !toggle.contains(e.target)) setOpen(false);
  });
  document.addEventListener('keydown', e => {
    if (e.key === 'Escape' && narrow.matches && check.checked) setOpen(false);
  });

  // Upstream searcher.js scrolls to the top. Our search panel is fixed.
  const panel = document.querySelector('#mdbook-search-wrapper');
  function preservePosition(e) {
    if (!panel?.classList.contains('hidden')) return;
    if (e.type === 'click' ? !e.target.closest('#mdbook-search-toggle') : !['s','/'].includes(e.key)) return;
    const y = scrollY;
    requestAnimationFrame(() => {
      if (!panel.classList.contains('hidden')) window.scrollTo(0,y);
    });
  }
  document.addEventListener('click', preservePosition, true);
  document.addEventListener('keydown', preservePosition, true);
})();
