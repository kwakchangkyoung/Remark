(function (root) {
    'use strict';

    function findSearchMatches(text, query) {
        if (!query) return [];
        var haystack = text.toLowerCase(), needle = query.toLowerCase();
        var matches = [], index = haystack.indexOf(needle);
        while (index !== -1) {
            matches.push({ start: index, end: index + needle.length });
            index = haystack.indexOf(needle, index + needle.length);
        }
        return matches;
    }

    if (typeof module !== 'undefined') {
        module.exports = { findSearchMatches: findSearchMatches };
    }
    if (!root.document) return;

    var bar = null, input = null, countLabel = null;
    var matches = [], ranges = [], currentIndex = 0, composing = false;

    function debug(message) {
        if (root.__REMARK_DIFF_DEBUG && root.webkit && root.webkit.messageHandlers && root.webkit.messageHandlers.viewerDebug) {
            root.webkit.messageHandlers.viewerDebug.postMessage(String(message));
        }
    }

    function reducedMotion() {
        return matchMedia('(prefers-reduced-motion: reduce)').matches;
    }

    function textPieces() {
        var content = document.getElementById('content');
        var pieces = [], offset = 0;
        if (!content) return pieces;
        var walker = document.createTreeWalker(content, NodeFilter.SHOW_TEXT, {
            acceptNode: function (node) {
                if (!node.nodeValue.trim()) return NodeFilter.FILTER_REJECT;
                return node.parentElement.closest('.alert-title,.diff-decoration') ? NodeFilter.FILTER_REJECT : NodeFilter.FILTER_ACCEPT;
            }
        });
        var node;
        while ((node = walker.nextNode())) {
            pieces.push({ node: node, start: offset, end: offset + node.nodeValue.length });
            offset += node.nodeValue.length;
        }
        return pieces;
    }

    function rangesForMatches(pieces, found) {
        return found.map(function (match) {
            var range = document.createRange(), started = false;
            pieces.forEach(function (piece) {
                if (match.end <= piece.start || match.start >= piece.end) return;
                var localStart = Math.max(match.start, piece.start) - piece.start;
                var localEnd = Math.min(match.end, piece.end) - piece.start;
                if (!started) {
                    range.setStart(piece.node, localStart);
                    started = true;
                }
                range.setEnd(piece.node, localEnd);
            });
            return started ? range : null;
        }).filter(function (range) { return range !== null; });
    }

    function updateCount() {
        countLabel.textContent = matches.length ? (currentIndex + 1) + '/' + matches.length : '0/0';
    }

    function applyHighlights() {
        if (!root.CSS || !CSS.highlights) return;
        CSS.highlights.delete('remark-search');
        CSS.highlights.delete('remark-search-current');
        if (!ranges.length) return;
        var all = new Highlight();
        ranges.forEach(function (range) { all.add(range); });
        var current = new Highlight();
        if (ranges[currentIndex]) current.add(ranges[currentIndex]);
        CSS.highlights.set('remark-search', all);
        CSS.highlights.set('remark-search-current', current);
    }

    function showCurrent(scroll) {
        if (!matches.length) {
            updateCount();
            applyHighlights();
            return;
        }
        currentIndex = (currentIndex + matches.length) % matches.length;
        updateCount();
        applyHighlights();
        if (scroll && ranges[currentIndex]) {
            var rect = ranges[currentIndex].getBoundingClientRect();
            var top = rect.top + window.scrollY - window.innerHeight * 0.35;
            window.scrollTo({ top: Math.max(0, top), behavior: reducedMotion() ? 'instant' : 'smooth' });
        }
    }

    function performSearch() {
        if (!bar || bar.hidden) return;
        var pieces = textPieces();
        var whole = pieces.map(function (piece) { return piece.node.nodeValue; }).join('');
        matches = findSearchMatches(whole, input.value);
        ranges = rangesForMatches(pieces, matches);
        if (currentIndex >= matches.length) currentIndex = 0;
        showCurrent(false);
        debug('search query=' + input.value + ' matches=' + matches.length);
    }

    function clearSearch() {
        matches = [];
        ranges = [];
        currentIndex = 0;
        if (root.CSS && CSS.highlights) {
            CSS.highlights.delete('remark-search');
            CSS.highlights.delete('remark-search-current');
        }
    }

    function close() {
        if (!bar) return;
        bar.hidden = true;
        clearSearch();
        debug('search closed');
    }

    function initialize() {
        if (bar) return;
        bar = document.createElement('div');
        bar.id = 'search-bar';
        bar.hidden = true;
        bar.innerHTML = '<input type="search" aria-label="문서 검색" placeholder="검색" autocomplete="off" autocorrect="off" autocapitalize="off" spellcheck="false"><span>0/0</span><button type="button" aria-label="이전 일치">↑</button><button type="button" aria-label="다음 일치">↓</button><button type="button" aria-label="검색 닫기">×</button>';
        document.body.appendChild(bar);
        input = bar.querySelector('input');
        countLabel = bar.querySelector('span');
        input.addEventListener('compositionstart', function () { composing = true; });
        input.addEventListener('compositionend', function () {
            composing = false;
            currentIndex = 0;
            performSearch();
        });
        input.addEventListener('input', function () {
            if (composing) return;
            currentIndex = 0;
            performSearch();
        });
        input.addEventListener('keydown', function (event) {
            if (event.key === 'Enter') {
                event.preventDefault();
                if (event.shiftKey) previous(); else next();
            } else if (event.key === 'Escape') {
                event.preventDefault();
                close();
            }
        });
        document.addEventListener('keydown', function (event) {
            if (event.key !== 'Escape' || !bar || bar.hidden) return;
            event.preventDefault();
            event.stopPropagation();
            close();
        }, true);
        bar.children[2].addEventListener('click', previous);
        bar.children[3].addEventListener('click', next);
        bar.children[4].addEventListener('click', close);
    }

    function open() {
        initialize();
        bar.hidden = false;
        input.focus();
        input.select();
        performSearch();
        debug('search opened');
    }

    function next() {
        if (!bar || bar.hidden) return;
        currentIndex += 1;
        showCurrent(true);
        debug('search next index=' + currentIndex);
    }

    function previous() {
        if (!bar || bar.hidden) return;
        currentIndex -= 1;
        showCurrent(true);
        debug('search previous index=' + currentIndex);
    }

    root.remarkSearch = {
        findSearchMatches: findSearchMatches,
        initialize: initialize,
        open: open,
        close: close,
        next: next,
        previous: previous,
        refresh: performSearch,
        isOpen: function () { return bar && !bar.hidden; }
    };
}(typeof window !== 'undefined' ? window : globalThis));
