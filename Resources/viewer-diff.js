(function (root) {
    'use strict';

    var core = root.remarkDiffCore || (typeof require !== 'undefined' ? require('./viewer-diff-core.js') : null);
    var diffUnits = core.diffUnits, diffTokens = core.diffTokens, deletionPositions = core.deletionPositions;
    var countPlaces = core.countPlaces, tokenRangeParts = core.tokenRangeParts, textForDiff = core.textForDiff;

    function normalized(element) {
        var clone = element.cloneNode(true);
        clone.removeAttribute('data-sourcepos');
        clone.querySelectorAll('[data-sourcepos]').forEach(function (node) { node.removeAttribute('data-sourcepos'); });
        return clone.outerHTML;
    }

    function collect(container) {
        var units = [];
        Array.prototype.forEach.call(container.children, function (node) {
            if (node.classList.contains('front-matter') || node.classList.contains('diff-decoration')) return;
            if (/^(UL|OL)$/.test(node.tagName)) {
                Array.prototype.forEach.call(node.children, function (li) {
                    if (li.classList.contains('diff-decoration')) return;
                    units.push({ type: 'li/' + node.tagName.toLowerCase(), key: normalized(li), text: li.textContent, node: li, list: node });
                });
            } else if (node.tagName === 'TABLE') {
                node.querySelectorAll('tr').forEach(function (tr) {
                    if (tr.classList.contains('diff-decoration')) return;
                    units.push({ type: 'tr/table', key: normalized(tr), text: tr.textContent, node: tr, table: node });
                });
            } else {
                units.push({ type: node.tagName.toLowerCase(), key: normalized(node), text: node.textContent, node: node });
            }
        });
        return units;
    }

    function parseUnits(html) {
        var template = document.createElement('template');
        template.innerHTML = html || '';
        return collect(template.content);
    }

    var baselineHTML = '', baselineUnits = [], currentHTML = '', expanded = new Set(), applyPhase = 'start';

    function debug(message) {
        if (root.__REMARK_DIFF_DEBUG && root.webkit && root.webkit.messageHandlers && root.webkit.messageHandlers.viewerDebug) {
            root.webkit.messageHandlers.viewerDebug.postMessage(String(message));
        }
    }


    function tokenRanges(unit, changed) {
        var pieces = [], offset = 0;
        var walker = document.createTreeWalker(unit.node, NodeFilter.SHOW_TEXT, {
            acceptNode: function (node) {
                return node.parentElement.closest('.alert-title,.diff-decoration') ? NodeFilter.FILTER_REJECT : NodeFilter.FILTER_ACCEPT;
            }
        });
        var node;
        while ((node = walker.nextNode())) {
            pieces.push({ node: node, start: offset, end: offset + node.nodeValue.length });
            offset += node.nodeValue.length;
        }
        pieces.forEach(function (piece) {
            piece.text = piece.node.nodeValue;
        });
        return tokenRangeParts(pieces, changed).filter(function (parts) { return parts.length > 0; }).map(function (parts) {
            var range = document.createRange();
            parts.forEach(function (part, partIndex) {
                var piece = pieces[part.pieceIndex];
                if (partIndex === 0) {
                    range.setStart(piece.node, part.start);
                }
                range.setEnd(piece.node, part.end);
            });
            return range;
        });
    }

    function clearDecorations() {
        if (root.CSS && CSS.highlights) CSS.highlights.delete('remark-change');
        document.querySelectorAll('.diff-added,.diff-modified').forEach(function (node) { node.classList.remove('diff-added', 'diff-modified'); });
        document.querySelectorAll('.diff-decoration').forEach(function (node) { node.remove() });
        var bar = document.getElementById('diff-bar');
        if (bar) bar.remove();
    }

    function topLevelContentChild(node, content) {
        var current = node;
        while (current && current.parentElement !== content) {
            current = current.parentElement;
        }
        return current;
    }

    function deletedHTMLFor(units) {
        var groups = [];
        units.forEach(function (unit) {
            var last = groups[groups.length - 1];
            if (last && last.type === unit.type) last.units.push(unit);
            else groups.push({ type: unit.type, units: [unit] });
        });
        return groups.map(function (group) {
            var html = group.units.map(function (unit) { return unit.key; }).join('');
            if (group.type === 'tr/table') return '<table><tbody>' + html + '</tbody></table>';
            if (group.type.indexOf('li/') === 0) return '<' + group.type.slice(3) + '>' + html + '</' + group.type.slice(3) + '>';
            return html;
        }).join('');
    }

    function addRowBar(unit, modified) {
        if (unit.type !== 'tr/table' || !unit.table) return;
        var rowRect = unit.node.getBoundingClientRect();
        var tableRect = unit.table.getBoundingClientRect();
        var bar = document.createElement('div');
        bar.className = 'diff-decoration diff-row-bar ' + (modified ? 'diff-modified' : 'diff-added');
        bar.style.top = (rowRect.top + window.scrollY) + 'px';
        bar.style.left = (tableRect.left + window.scrollX - 16) + 'px';
        bar.style.height = rowRect.height + 'px';
        document.body.appendChild(bar);
    }

    function markerFor(unit, count, html) {
        var marker;
        if (unit.type.indexOf('li/') === 0) {
            marker = document.createElement('li');
        } else if (unit.type === 'tr/table') {
            marker = document.createElement('tr');
            var td = document.createElement('td'); td.colSpan = 20; marker.appendChild(td);
        } else marker = document.createElement('div');
        marker.className = 'diff-decoration diff-deletion';
        var target = marker.firstChild || marker;
        var button = document.createElement('button');
        button.type = 'button'; button.className = 'diff-deletion-toggle'; button.textContent = '삭제 ' + count + '개';
        target.appendChild(button);
        var hidden = document.createElement('div');
        hidden.className = 'diff-deleted-content'; hidden.hidden = true; hidden.innerHTML = html;
        target.appendChild(hidden);
        button.addEventListener('click', function () { hidden.hidden = !hidden.hidden; });
        return marker;
    }

    function applyInner(html) {
        applyPhase = 'clear-decorations';
        clearDecorations();
        applyPhase = 'parse-next';
        currentHTML = html || '';
        var nextUnits = collect(document.getElementById('content'));
        var rawUnits = parseUnits(currentHTML);
        nextUnits.forEach(function (unit, index) {
            if (rawUnits[index]) {
                unit.text = rawUnits[index].text;
                unit.key = rawUnits[index].key;
                unit.type = rawUnits[index].type;
            }
        });
        applyPhase = 'diff-units';
        var diff = diffUnits(baselineUnits, nextUnits);
        var highlight = null, ranges = [], rowBars = [];
        if (root.CSS && CSS.highlights) highlight = new Highlight();
        applyPhase = 'mark-modified';
        diff.modified.forEach(function (mod) {
            var unit = nextUnits[mod.newIndex];
            unit.node.classList.add('diff-modified');
            rowBars.push({ unit: unit, modified: true });
            if (highlight) {
                var tokenDiff = diffTokens(textForDiff(baselineUnits[mod.oldIndex]), textForDiff(unit));
                applyPhase = 'token-ranges';
                var rangesForUnit = tokenRanges(unit, tokenDiff.changed);
                debug('highlight-ranges unit=' + unit.type + ' texts=' + JSON.stringify(rangesForUnit.map(function (range) { return range.toString(); })));
                rangesForUnit.forEach(function (range) { applyPhase = 'highlight-add'; highlight.add(range); });
            }
        });
        applyPhase = 'mark-inserted';
        diff.inserted.forEach(function (index) {
            nextUnits[index].node.classList.add('diff-added');
            rowBars.push({ unit: nextUnits[index], modified: false });
        });
        applyPhase = 'highlight-set';
        if (highlight && highlight.size) CSS.highlights.set('remark-change', highlight);

        applyPhase = 'deletion-positions';
        var removalGroups = deletionPositions(diff, baselineUnits, nextUnits);
        removalGroups.forEach(function (group) {
            applyPhase = 'deletion-marker';
            var htmlText = deletedHTMLFor(group.units);
            var marker = markerFor(group.units[0], group.units.length, htmlText);
            var content = document.getElementById('content');
            var anchor = group.afterNewIndex >= 0 && nextUnits[group.afterNewIndex] ? nextUnits[group.afterNewIndex].node : null;
            if (marker.tagName === 'LI' && anchor && anchor.parentElement && /^(UL|OL)$/.test(anchor.parentElement.tagName)) {
                anchor.parentElement.insertBefore(marker, anchor.nextSibling);
                var itemPosition = 0;
                Array.prototype.forEach.call(anchor.parentElement.children, function (child) {
                    if (child === marker) return;
                    if (!child.classList.contains('diff-decoration') && child.compareDocumentPosition(marker) & Node.DOCUMENT_POSITION_FOLLOWING) itemPosition += 1;
                });
                debug('deletion-marker type=' + group.units[0].type + ' after-item=' + itemPosition + ' after-new-index=' + group.afterNewIndex);
            } else if (marker.tagName === 'TR' && anchor && anchor.parentElement) {
                anchor.parentElement.insertBefore(marker, anchor.nextSibling);
                var rowPosition = 0;
                Array.prototype.forEach.call(anchor.parentElement.children, function (child) {
                    if (child === marker) return;
                    if (!child.classList.contains('diff-decoration') && child.compareDocumentPosition(marker) & Node.DOCUMENT_POSITION_FOLLOWING) rowPosition += 1;
                });
                debug('deletion-marker type=' + group.units[0].type + ' after-row=' + rowPosition + ' after-new-index=' + group.afterNewIndex);
            } else {
                if (marker.tagName === 'LI' || marker.tagName === 'TR') {
                    var div = document.createElement('div');
                    div.className = marker.className;
                    while (marker.firstChild) div.appendChild(marker.firstChild);
                    marker = div;
                }
                var topLevel = anchor ? topLevelContentChild(anchor, content) : null;
                content.insertBefore(marker, topLevel ? topLevel.nextSibling : content.firstChild);
                var blockPosition = 0;
                Array.prototype.forEach.call(content.children, function (child) {
                    if (child === marker) return;
                    if (!child.classList.contains('diff-decoration') && !child.classList.contains('front-matter') && child.compareDocumentPosition(marker) & Node.DOCUMENT_POSITION_FOLLOWING) blockPosition += 1;
                });
                debug('deletion-marker type=' + group.units[0].type + ' after-block=' + blockPosition + ' after-new-index=' + group.afterNewIndex);
            }
        });
        rowBars.forEach(function (item) { addRowBar(item.unit, item.modified); });
        var places = countPlaces(diff, removalGroups);
        applyPhase = 'make-bar';
        makeBar(places);
        applyPhase = 'done';
        return { added: diff.inserted.length, modified: diff.modified.length, removed: diff.removed.length, places: places, diffMilliseconds: 0 };
    }

    var changeIndex = -1;
    function changeTargets() {
        return Array.prototype.slice.call(document.querySelectorAll('.diff-added,.diff-modified,.diff-deletion'));
    }
    function scrollToChange(delta) {
        var targets = changeTargets();
        if (!targets.length) return;
        debug('change-move delta=' + delta);
        changeIndex = (changeIndex + delta + targets.length) % targets.length;
        var top = targets[changeIndex].getBoundingClientRect().top + window.scrollY - 84;
        window.scrollTo({ top: top, behavior: matchMedia('(prefers-reduced-motion: reduce)').matches ? 'auto' : 'smooth' });
        var label = document.querySelector('#diff-bar span');
        if (label) label.textContent = '변경 ' + (changeIndex + 1) + '/' + targets.length;
    }
    function makeBar(places) {
        if (!places) return;
        changeIndex = -1;
        var bar = document.createElement('div');
        bar.id = 'diff-bar'; bar.className = 'diff-decoration';
        bar.innerHTML = '<span>변경 ' + places + '곳</span><button type="button" aria-label="이전 변경">↑</button><button type="button" aria-label="다음 변경">↓</button><button type="button" aria-label="변경 확인">확인</button>';
        document.body.appendChild(bar);
        bar.children[1].addEventListener('click', function () { scrollToChange(-1); });
        bar.children[2].addEventListener('click', function () { scrollToChange(1); });
        bar.children[3].addEventListener('click', confirmChanges);
    }

    function apply(html) {
        try {
            return applyInner(html);
        } catch (error) {
            throw new Error('diff-apply phase=' + applyPhase + ' ' + (error.name || 'Error') + ': ' + (error.message || error) + '\n' + (error.stack || ''));
        }
    }

    function setBaseline(html) {
        baselineHTML = html || '';
        baselineUnits = parseUnits(baselineHTML);
    }
    function confirmChanges() {
        setBaseline(currentHTML);
        clearDecorations();
        debug('confirm remaining=' + changeTargets().length + ' bar=' + (document.getElementById('diff-bar') ? 1 : 0));
    }
    function headingsWithChanges() {
        var headings = Array.prototype.slice.call(document.querySelectorAll('h1,h2,h3,h4,h5,h6'));
        return headings.map(function (heading, index) {
            var level = Number(heading.tagName[1]);
            var node = heading.nextElementSibling;
            var changed = heading.classList.contains('diff-added') || heading.classList.contains('diff-modified');
            while (node && (!/^H[1-6]$/.test(node.tagName) || Number(node.tagName[1]) > level) && node !== headings[index + 1]) {
                if (
                (node.matches && node.matches('.diff-added,.diff-modified,.diff-deletion')) ||
                (node.querySelector && node.querySelector('.diff-added,.diff-modified,.diff-deletion'))
            ) changed = true;
                node = node.nextElementSibling;
            }
            return { text: heading.textContent, level: level, changed: changed };
        });
    }

    root.remarkDiff = { diffUnits: diffUnits, diffTokens: diffTokens, deletionPositions: deletionPositions, deletedHTMLFor: deletedHTMLFor, countPlaces: countPlaces, tokenRangeParts: tokenRangeParts, clearDecorations: clearDecorations, setBaseline: setBaseline, apply: apply, confirmChanges: confirmChanges, scrollToChange: scrollToChange, headingsWithChanges: headingsWithChanges };
    if (typeof module !== 'undefined') module.exports = root.remarkDiff;
}(typeof window !== 'undefined' ? window : globalThis));
