(function (root) {
    'use strict';

    function buildTocModel(blocks) {
        var entries = [], total = { checked: 0, count: 0 }, current = -1;
        blocks.forEach(function (block) {
            if (block.type === 'heading') {
                entries.push({
                    level: block.level,
                    text: block.text,
                    directChecked: 0,
                    directCount: 0,
                    checked: 0,
                    count: 0
                });
                current = entries.length - 1;
                return;
            }
            total.count += 1;
            if (block.checked) total.checked += 1;
            if (current >= 0) {
                entries[current].directCount += 1;
                if (block.checked) entries[current].directChecked += 1;
            }
        });

        var stack = [];
        entries.forEach(function (entry) {
            entry.checked = entry.directChecked;
            entry.count = entry.directCount;
            while (stack.length && stack[stack.length - 1].level >= entry.level) stack.pop();
            stack.forEach(function (parent) {
                parent.checked += entry.directChecked;
                parent.count += entry.directCount;
            });
            stack.push(entry);
        });
        return { entries: entries, total: total };
    }

    if (typeof module !== 'undefined') {
        module.exports = { buildTocModel: buildTocModel };
    }
    if (!root.document) return;

    var sidebar = null, entries = [], visible = false;

    function debug(message) {
        if (root.__REMARK_DIFF_DEBUG && root.webkit && root.webkit.messageHandlers && root.webkit.messageHandlers.viewerDebug) {
            root.webkit.messageHandlers.viewerDebug.postMessage(String(message));
        }
    }

    function collectBlocks() {
        var content = document.getElementById('content');
        var blocks = [], headingNodes = [];
        if (!content) return { blocks: blocks, headingNodes: headingNodes };
        content.querySelectorAll('h1,h2,h3,h4,input[type="checkbox"]').forEach(function (node) {
            if (/^H[1-4]$/.test(node.tagName)) {
                blocks.push({ type: 'heading', level: Number(node.tagName[1]), text: node.textContent.trim() });
                headingNodes.push(node);
            } else {
                blocks.push({ type: 'task', checked: node.checked });
            }
        });
        return { blocks: blocks, headingNodes: headingNodes };
    }

    function reducedMotion() {
        return matchMedia('(prefers-reduced-motion: reduce)').matches;
    }

    function moveToHeading(node) {
        var top = node.getBoundingClientRect().top + window.scrollY - 84;
        window.scrollTo({ top: Math.max(0, top), behavior: reducedMotion() ? 'instant' : 'smooth' });
    }

    function updateCurrent() {
        if (!entries.length) return;
        var line = window.scrollY + 96, currentIndex = 0;
        entries.forEach(function (entry, index) {
            if (entry.node.getBoundingClientRect().top + window.scrollY <= line) currentIndex = index;
        });
        entries.forEach(function (entry, index) {
            entry.button.classList.toggle('toc-current', index === currentIndex);
            if (index === currentIndex) entry.button.setAttribute('aria-current', 'location');
            else entry.button.removeAttribute('aria-current');
        });
    }

    function updateLayout() {
        if (!sidebar) return;
        var fitsMargin = (window.innerWidth - 720) / 2 >= 250;
        sidebar.classList.toggle('toc-wide', fitsMargin);
        sidebar.classList.toggle('toc-overlay', !fitsMargin);
    }

    function refresh() {
        if (!sidebar) return;
        var collected = collectBlocks();
        var model = buildTocModel(collected.blocks);
        entries = model.entries;
        entries.forEach(function (entry, index) {
            entry.node = collected.headingNodes[index];
        });
        var changed = root.remarkDiff ? root.remarkDiff.headingsWithChanges().filter(function (heading) { return heading.level <= 4; }) : [];
        var list = document.createElement('ol');
        list.className = 'toc-list';
        entries.forEach(function (entry, index) {
            var item = document.createElement('li');
            var button = document.createElement('button');
            button.type = 'button';
            button.className = 'toc-entry toc-level-' + entry.level;
            var text = document.createElement('span');
            text.className = 'toc-text';
            text.textContent = entry.text;
            button.appendChild(text);
            if (entry.count) {
                var progress = document.createElement('span');
                progress.className = 'toc-progress';
                progress.textContent = entry.checked + '/' + entry.count;
                button.appendChild(progress);
            }
            if (changed[index] && changed[index].changed) {
                var dot = document.createElement('span');
                dot.className = 'toc-change-dot';
                dot.textContent = '•';
                dot.title = '변경 있음';
                button.appendChild(dot);
            }
            button.addEventListener('click', function () { moveToHeading(entry.node); });
            entry.button = button;
            item.appendChild(button);
            list.appendChild(item);
        });
        var total = sidebar.querySelector('.toc-total');
        if (model.total.count) {
            total.textContent = '체크리스트 ' + model.total.checked + '/' + model.total.count;
            total.hidden = false;
        } else {
            total.hidden = true;
        }
        var oldList = sidebar.querySelector('.toc-list');
        if (oldList) oldList.remove();
        sidebar.appendChild(list);
        updateLayout();
        updateCurrent();
    }

    function initialize() {
        if (sidebar) return;
        sidebar = document.createElement('nav');
        sidebar.id = 'toc-sidebar';
        sidebar.setAttribute('aria-label', '문서 목차');
        sidebar.innerHTML = '<div class="toc-heading">목차</div><div class="toc-total" hidden></div>';
        document.body.appendChild(sidebar);
        visible = root.__REMARK_TOC_VISIBLE === true;
        sidebar.hidden = !visible;
        window.addEventListener('resize', updateLayout);
        window.addEventListener('scroll', function () { updateCurrent(); }, { passive: true });
        refresh();
    }

    root.remarkToc = {
        buildTocModel: buildTocModel,
        initialize: initialize,
        refresh: refresh,
        setVisible: function (value) {
            visible = value === true;
            if (sidebar) sidebar.hidden = !visible;
            if (visible) refresh();
            debug('toc visible=' + visible);
        },
        isVisible: function () { return visible; }
    };
}(typeof window !== 'undefined' ? window : globalThis));
