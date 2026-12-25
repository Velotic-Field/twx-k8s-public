// Populate the sidebar
//
// This is a script, and not included directly in the page, to control the total size of the book.
// The TOC contains an entry for each page, so if each page includes a copy of the TOC,
// the total size of the page becomes O(n**2).
class MDBookSidebarScrollbox extends HTMLElement {
    constructor() {
        super();
    }
    connectedCallback() {
        this.innerHTML = '<ol class="chapter"><li class="chapter-item expanded "><li class="part-title">Start here</li></li><li class="chapter-item expanded "><span class="chapter-link-wrapper"><a href="01-introduction.html"><strong aria-hidden="true">1.</strong> Overview</a></span></li><li class="chapter-item expanded "><li class="part-title">Azure infrastructure</li></li><li class="chapter-item expanded "><span class="chapter-link-wrapper"><a href="02-resource-group-vnet-subnets.html"><strong aria-hidden="true">2.</strong> Azure networking</a></span></li><li class="chapter-item expanded "><span class="chapter-link-wrapper"><a href="03-container-registry.html"><strong aria-hidden="true">3.</strong> Container registry</a></span></li><li class="chapter-item expanded "><span class="chapter-link-wrapper"><a href="04-helm-chart-repository.html"><strong aria-hidden="true">4.</strong> Helm repository</a></span></li><li class="chapter-item expanded "><span class="chapter-link-wrapper"><a href="05-aks-cluster.html"><strong aria-hidden="true">5.</strong> AKS cluster</a></span></li><li class="chapter-item expanded "><span class="chapter-link-wrapper"><a href="06-monitoring-stack.html"><strong aria-hidden="true">6.</strong> Monitoring</a></span></li><li class="chapter-item expanded "><span class="chapter-link-wrapper"><a href="07-certificate-manager.html"><strong aria-hidden="true">7.</strong> Certificate Manager</a></span></li><li class="chapter-item expanded "><span class="chapter-link-wrapper"><a href="08-ingress-dns-zone-and-public-ip.html"><strong aria-hidden="true">8.</strong> Ingress, DNS and TLS</a></span></li><li class="chapter-item expanded "><span class="chapter-link-wrapper"><a href="09-azure-postgresql-flexible-server.html"><strong aria-hidden="true">9.</strong> PostgreSQL</a></span></li><li class="chapter-item expanded "><span class="chapter-link-wrapper"><a href="10-storage-account.html"><strong aria-hidden="true">10.</strong> Storage</a></span></li><li class="chapter-item expanded "><li class="part-title">Deployment</li></li><li class="chapter-item expanded "><span class="chapter-link-wrapper"><a href="11-helm-chart-and-twx-deployment.html"><strong aria-hidden="true">11.</strong> Helm charts</a></span></li><li class="chapter-item expanded "><span class="chapter-link-wrapper"><a href="12-deploying-first-standalone-thingworx.html"><strong aria-hidden="true">12.</strong> Standalone deployment</a></span></li><li class="chapter-item expanded "><span class="chapter-link-wrapper"><a href="13-change-database-and-add-emc.html"><strong aria-hidden="true">13.</strong> Database and eMC</a></span></li><li class="chapter-item expanded "><span class="chapter-link-wrapper"><a href="14-from-standalone-to-ha.html"><strong aria-hidden="true">14.</strong> High availability</a></span></li><li class="chapter-item expanded "><li class="part-title">Operations</li></li><li class="chapter-item expanded "><span class="chapter-link-wrapper"><a href="15-additional-situations.html"><strong aria-hidden="true">15.</strong> Deployment options</a></span></li><li class="chapter-item expanded "><span class="chapter-link-wrapper"><a href="17-deploying-thingworx-10.html"><strong aria-hidden="true">16.</strong> ThingWorx 10.x</a></span></li><li class="chapter-item expanded "><span class="chapter-link-wrapper"><a href="16-upgrading-thingworx.html"><strong aria-hidden="true">17.</strong> Upgrades</a></span></li><li class="chapter-item expanded "><li class="part-title">Reference</li></li><li class="chapter-item expanded "><span class="chapter-link-wrapper"><a href="license.html"><strong aria-hidden="true">18.</strong> License</a></span></li></ol>';
        // Set the current, active page, and reveal it if it's hidden
        let current_page = document.location.href.toString().split('#')[0].split('?')[0];
        if (current_page.endsWith('/')) {
            current_page += 'index.html';
        }
        const links = Array.prototype.slice.call(this.querySelectorAll('a'));
        const l = links.length;
        for (let i = 0; i < l; ++i) {
            const link = links[i];
            const href = link.getAttribute('href');
            if (href && !href.startsWith('#') && !/^(?:[a-z+]+:)?\/\//.test(href)) {
                link.href = path_to_root + href;
            }
            // The 'index' page is supposed to alias the first chapter in the book.
            // Check both with and without the '.html' suffix to be robust against pretty URLs
            if (link.href.replace(/\.html$/, '') === current_page.replace(/\.html$/, '')
                || i === 0
                && path_to_root === ''
                && current_page.endsWith('/index.html')) {
                link.classList.add('active');
                let parent = link.parentElement;
                while (parent) {
                    if (parent.tagName === 'LI' && parent.classList.contains('chapter-item')) {
                        parent.classList.add('expanded');
                    }
                    parent = parent.parentElement;
                }
            }
        }
        // Track and set sidebar scroll position
        this.addEventListener('click', e => {
            if (e.target.tagName === 'A') {
                const clientRect = e.target.getBoundingClientRect();
                const sidebarRect = this.getBoundingClientRect();
                sessionStorage.setItem('sidebar-scroll-offset', clientRect.top - sidebarRect.top);
            }
        }, { passive: true });
        const sidebarScrollOffset = sessionStorage.getItem('sidebar-scroll-offset');
        sessionStorage.removeItem('sidebar-scroll-offset');
        if (sidebarScrollOffset !== null) {
            // preserve sidebar scroll position when navigating via links within sidebar
            const activeSection = this.querySelector('.active');
            if (activeSection) {
                const clientRect = activeSection.getBoundingClientRect();
                const sidebarRect = this.getBoundingClientRect();
                const currentOffset = clientRect.top - sidebarRect.top;
                this.scrollTop += currentOffset - parseFloat(sidebarScrollOffset);
            }
        } else {
            // scroll sidebar to current active section when navigating via
            // 'next/previous chapter' buttons
            const activeSection = document.querySelector('#mdbook-sidebar .active');
            if (activeSection) {
                activeSection.scrollIntoView({ block: 'center' });
            }
        }
        // Toggle buttons
        const sidebarAnchorToggles = document.querySelectorAll('.chapter-fold-toggle');
        function toggleSection(ev) {
            ev.currentTarget.parentElement.parentElement.classList.toggle('expanded');
        }
        Array.from(sidebarAnchorToggles).forEach(el => {
            el.addEventListener('click', toggleSection);
        });
    }
}
window.customElements.define('mdbook-sidebar-scrollbox', MDBookSidebarScrollbox);

