(function () {
    'use strict';

    var SVG_OPEN = '<svg width="16" height="16" viewBox="0 0 16 16" fill="none" stroke="currentColor" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true" focusable="false">';
    var ALERT_DEFINITIONS = {
        NOTE: {
            label: 'Note',
            icon: SVG_OPEN + '<circle cx="8" cy="8" r="6.4"/><path d="M8 7.3v3.9"/><path d="M8 4.7h.01"/></svg>'
        },
        TIP: {
            label: 'Tip',
            icon: SVG_OPEN + '<path d="M8 2.4 13.6 8 8 13.6 2.4 8Z"/><path d="M8 5.6v2.8"/><path d="M8 11h.01"/></svg>'
        },
        IMPORTANT: {
            label: 'Important',
            icon: SVG_OPEN + '<rect x="3" y="3" width="10" height="10" rx="2"/><path d="M8 5.4v3"/><path d="M8 10.9h.01"/></svg>'
        },
        WARNING: {
            label: 'Warning',
            icon: SVG_OPEN + '<path d="M8 2.8 14.2 13H1.8Z"/><path d="M8 6.3v3"/><path d="M8 11.2h.01"/></svg>'
        },
        CAUTION: {
            label: 'Caution',
            icon: SVG_OPEN + '<path d="M5.4 2.5h5.2l2.9 2.9v5.2l-2.9 2.9H5.4l-2.9-2.9V5.4Z"/><path d="M8 5v3.4"/><path d="M8 11h.01"/></svg>'
        }
    };
    var ALERT_PATTERN = /^\[!(NOTE|TIP|IMPORTANT|WARNING|CAUTION)\]\s*/i;

    function removeLeadingText(element, length) {
        var walker = document.createTreeWalker(element, NodeFilter.SHOW_TEXT);
        var remaining = length;

        while (remaining > 0) {
            var node = walker.nextNode();
            if (!node) {
                break;
            }

            var textLength = node.nodeValue.length;
            if (textLength <= remaining) {
                remaining -= textLength;
                node.nodeValue = '';
            } else {
                node.nodeValue = node.nodeValue.slice(remaining);
                remaining = 0;
            }
        }
    }

    function makeTitle(definition) {
        var title = document.createElement('div');
        var icon = document.createElement('span');
        var label = document.createElement('span');

        title.className = 'alert-title';
        icon.className = 'alert-icon';
        icon.innerHTML = definition.icon;
        label.textContent = definition.label;
        title.appendChild(icon);
        title.appendChild(label);
        return title;
    }

    function transformAlerts(root) {
        var scope = root || document;
        var blockquotes = Array.prototype.slice.call(scope.querySelectorAll('blockquote'));
        if (scope.nodeType === 1 && scope.tagName === 'BLOCKQUOTE') {
            blockquotes.unshift(scope);
        }
        blockquotes.forEach(function (blockquote) {
            if (blockquote.classList.contains('alert')) {
                return;
            }

            var firstParagraph = blockquote.firstElementChild;
            if (!firstParagraph || firstParagraph.tagName !== 'P') {
                return;
            }

            var match = firstParagraph.textContent.match(ALERT_PATTERN);
            if (!match) {
                return;
            }

            var type = match[1].toUpperCase();
            var definition = ALERT_DEFINITIONS[type];
            blockquote.classList.add('alert', 'alert-' + type.toLowerCase());
            removeLeadingText(firstParagraph, match[0].length);

            if (!firstParagraph.textContent.trim() && !firstParagraph.querySelector('img')) {
                firstParagraph.remove();
            }
            blockquote.insertBefore(makeTitle(definition), blockquote.firstChild);
        });
    }

    function hasHighlightAPI() {
        return typeof CSS !== 'undefined' && 'highlights' in CSS;
    }

    function headingFragmentForText(text, used) {
        var base = (text || '').normalize('NFC').trim().toLowerCase()
            .replace(/[^\p{L}\p{N}\s_-]/gu, '')
            .replace(/\s+/g, '-');
        var count = used[base] || 0;
        used[base] = count + 1;
        return count === 0 ? base : base + '-' + count;
    }

    function scrollToHeadingFragment(fragment) {
        if (!fragment) return false;
        var wanted = fragment;
        try {
            wanted = decodeURIComponent(wanted);
        } catch (error) {
        }
        wanted = wanted.normalize('NFC').toLowerCase();
        var used = {};
        var headings = document.querySelectorAll('#content h1,#content h2,#content h3,#content h4,#content h5,#content h6');
        var match = null;
        for (var index = 0; index < headings.length && !match; index += 1) {
            if (headingFragmentForText(headings[index].textContent, used) === wanted) match = headings[index];
        }
        // 정확히 맞는 제목이 없으면 앞 번호("3.")와 끝 괄호("(세 서버 공통)")를 뺀 제목으로 다시 찾는다.
        for (var looseIndex = 0; looseIndex < headings.length && !match; looseIndex += 1) {
            if (headingFragmentForText(looseHeadingText(headings[looseIndex].textContent), {}) === wanted) match = headings[looseIndex];
        }
        if (!match) return false;
        var top = match.getBoundingClientRect().top + window.scrollY - 84;
        window.scrollTo({ top: Math.max(0, top), behavior: 'instant' });
        return true;
    }

    function looseHeadingText(text) {
        return (text || '').trim()
            .replace(/^\d+(\.\d+)*\.?\s+/, '')
            .replace(/\s*\([^()]*\)$/, '');
    }

    window.remarkViewerScrollToFragment = scrollToHeadingFragment;
    window.remarkViewerHeadingFragmentForText = headingFragmentForText;

    function postReady() {
        if (window.remarkViewerUpdate) {
            window.remarkViewerUpdate.captureInitial();
        }
        transformAlerts(document);
        if (window.remarkToc) window.remarkToc.initialize();
        if (window.remarkSearch) window.remarkSearch.initialize();
        window.webkit.messageHandlers.viewerReady.postMessage({
            highlightSupport: hasHighlightAPI()
        });
    }

    window.remarkViewer = Object.freeze({
        transformAlerts: transformAlerts,
        update: function (bodyHTML, frontMatterHTML) {
            return window.remarkViewerUpdate ? window.remarkViewerUpdate.update(bodyHTML, frontMatterHTML) : undefined;
        }
    });

    if (document.readyState === 'loading') {
        document.addEventListener('DOMContentLoaded', postReady, { once: true });
    } else {
        postReady();
    }
}());
