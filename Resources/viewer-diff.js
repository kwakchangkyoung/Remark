(function (root) {
    'use strict';

    function dice(a, b) {
        var aw = new Set(a.toLowerCase().split(/\s+/).filter(Boolean));
        var bw = new Set(b.toLowerCase().split(/\s+/).filter(Boolean));
        var both = 0;
        aw.forEach(function (word) { if (bw.has(word)) both += 1; });
        return aw.size + bw.size ? 2 * both / (aw.size + bw.size) : 1;
    }

    function lcsMatches(a, b, equal, cap) {
        var prefix = 0;
        while (prefix < a.length && prefix < b.length && equal(a[prefix], b[prefix])) prefix += 1;
        var suffix = 0;
        while (suffix < a.length - prefix && suffix < b.length - prefix && equal(a[a.length - 1 - suffix], b[b.length - 1 - suffix])) suffix += 1;
        var am = a.slice(prefix, a.length - suffix), bm = b.slice(prefix, b.length - suffix);
        if (am.length * bm.length > cap) {
            return { prefix: prefix, suffix: suffix, middle: [], capped: true, am: am, bm: bm };
        }
        var table = Array.from({ length: am.length + 1 }, function () { return new Array(bm.length + 1).fill(0); });
        for (var i = am.length - 1; i >= 0; i -= 1) {
            for (var j = bm.length - 1; j >= 0; j -= 1) {
                table[i][j] = equal(am[i], bm[j]) ? table[i + 1][j + 1] + 1 : Math.max(table[i + 1][j], table[i][j + 1]);
            }
        }
        var middle = [];
        i = 0; j = 0;
        while (i < am.length && j < bm.length) {
            if (equal(am[i], bm[j])) {
                middle.push([prefix + i, prefix + j]); i += 1; j += 1;
            } else if (table[i + 1][j] >= table[i][j + 1]) i += 1;
            else j += 1;
        }
        return { prefix: prefix, suffix: suffix, middle: middle, capped: false, am: am, bm: bm };
    }

    function diffUnits(base, next) {
        var equal = function (x, y) { return x.type === y.type && x.key === y.key; };
        var lcs = lcsMatches(base, next, equal, 4000000);
        var matchedA = new Set(), matchedB = new Set(), matches = [];
        for (var k = 0; k < lcs.prefix; k += 1) { matchedA.add(k); matchedB.add(k); matches.push([k, k]); }
        lcs.middle.forEach(function (pair) { matchedA.add(pair[0]); matchedB.add(pair[1]); matches.push(pair); });
        for (k = 0; k < lcs.suffix; k += 1) {
            var ai = base.length - lcs.suffix + k, bi = next.length - lcs.suffix + k;
            matchedA.add(ai); matchedB.add(bi); matches.push([ai, bi]);
        }
        var removed = [], inserted = [], modified = [], ai2 = 0, bi2 = 0;
        function pairGap(aa, bb) {
            var usedB = new Set();
            var lastB = -1;
            aa.forEach(function (aIndex) {
                var best = -1, bestScore = 0;
                bb.forEach(function (bIndex) {
                    if (bIndex <= lastB || usedB.has(bIndex) || base[aIndex].type !== next[bIndex].type) return;
                    var score = dice(base[aIndex].text || '', next[bIndex].text || '');
                    if (score > bestScore) { bestScore = score; best = bIndex; }
                });
                if (best >= 0 && bestScore >= 0.5) {
                    usedB.add(best); lastB = best; modified.push({ oldIndex: aIndex, newIndex: best, similarity: bestScore });
                }
            });
            modified.sort(function (x, y) { return x.newIndex - y.newIndex; });
            var modifiedOld = new Set(modified.map(function (x) { return x.oldIndex; }));
            var modifiedNew = new Set(modified.map(function (x) { return x.newIndex; }));
            aa.forEach(function (x) { if (!modifiedOld.has(x)) removed.push(x); });
            bb.forEach(function (x) { if (!modifiedNew.has(x)) inserted.push(x); });
        }
        var events = [];
        matches.sort(function (x, y) { return x[0] - y[0]; });
        var cursorA = 0, cursorB = 0;
        matches.concat([[base.length, next.length]]).forEach(function (pair) {
            var aa = [], bb = [];
            while (cursorA < pair[0]) aa.push(cursorA++);
            while (cursorB < pair[1]) bb.push(cursorB++);
            if (aa.length || bb.length) pairGap(aa, bb);
            cursorA = pair[0] + 1; cursorB = pair[1] + 1;
        });
        return { matches: matches, removed: removed, inserted: inserted, modified: modified, capped: lcs.capped };
    }

    function deletionPositions(diff, base, next) {
        var newByOld = new Map();
        (diff.matches || []).forEach(function (pair) { newByOld.set(pair[0], pair[1]); });
        (diff.modified || []).forEach(function (pair) { newByOld.set(pair.oldIndex, pair.newIndex); });
        var groups = [];
        diff.removed.forEach(function (oldIndex) {
            var last = groups[groups.length - 1];
            if (last && last.end + 1 === oldIndex) { last.end = oldIndex; last.units.push(base[oldIndex]); }
            else groups.push({ start: oldIndex, end: oldIndex, units: [base[oldIndex]] });
        });
        return groups.map(function (group) {
            var afterNewIndex = -1;
            for (var index = group.start - 1; index >= 0; index -= 1) {
                if (newByOld.has(index)) { afterNewIndex = newByOld.get(index); break; }
            }
            return { start: group.start, end: group.end, count: group.units.length, units: group.units, afterNewIndex: afterNewIndex };
        });
    }

    function tokens(text) {
        return text.match(/[\p{L}\p{N}_]+|[^\s\p{L}\p{N}_]+/gu) || [];
    }

    function diffTokens(oldText, newText) {
        var a = tokens(oldText), b = tokens(newText);
        if (a.length * b.length > 200000) return { changed: new Set(), capped: true };
        var lcs = lcsMatches(a, b, function (x, y) { return x === y; }, 200000);
        var unchanged = new Set();
        for (var k = 0; k < lcs.prefix; k += 1) unchanged.add(k);
        lcs.middle.forEach(function (pair) { unchanged.add(pair[1]); });
        for (k = 0; k < lcs.suffix; k += 1) unchanged.add(b.length - lcs.suffix + k);
        var changed = new Set();
        for (var index = 0; index < b.length; index += 1) if (!unchanged.has(index)) changed.add(index);
        return { changed: changed, capped: lcs.capped };
    }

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

    var baselineHTML = '', baselineUnits = [], currentHTML = '', expanded = new Set();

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
        var whole = pieces.map(function (piece) { return piece.node.nodeValue; }).join('');
        var ranges = [], tokenIndex = 0;
        var re = /[\p{L}\p{N}_]+|[^\s\p{L}\p{N}_]+/gu, match;
        while ((match = re.exec(whole))) {
            if (changed.has(tokenIndex)) {
                var range = document.createRange(), tokenStart = match.index, tokenEnd = match.index + match[0].length;
                pieces.forEach(function (piece) {
                    if (tokenEnd <= piece.start || tokenStart >= piece.end) return;
                    var localStart = Math.max(tokenStart, piece.start) - piece.start;
                    var localEnd = Math.min(tokenEnd, piece.end) - piece.start;
                    if (range.startContainer === range.endContainer || !range.startContainer.nodeType) {
                        try { range.setStart(piece.node, localStart); } catch (error) {}
                    }
                    try { range.setEnd(piece.node, localEnd); } catch (error) {}
                });
                ranges.push(range);
            }
            tokenIndex += 1;
        }
        return ranges;
    }

    function clearDecorations() {
        if (root.CSS && CSS.highlights) CSS.highlights.delete('remark-change');
        document.querySelectorAll('.diff-added,.diff-modified').forEach(function (node) { node.classList.remove('diff-added', 'diff-modified'); });
        document.querySelectorAll('.diff-decoration').forEach(function (node) { node.remove() });
        var bar = document.getElementById('diff-bar');
        if (bar) bar.remove();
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

    function apply(html) {
        clearDecorations();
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
        var diff = diffUnits(baselineUnits, nextUnits);
        var highlight = null, ranges = [];
        if (root.CSS && CSS.highlights) highlight = new Highlight();
        diff.modified.forEach(function (mod) {
            var unit = nextUnits[mod.newIndex];
            unit.node.classList.add('diff-modified');
            if (highlight) {
                var tokenDiff = diffTokens(baselineUnits[mod.oldIndex].text || '', unit.text || '');
                tokenRanges(unit, tokenDiff.changed).forEach(function (range) { highlight.add(range); });
            }
        });
        diff.inserted.forEach(function (index) { nextUnits[index].node.classList.add('diff-added'); });
        if (highlight && highlight.size) CSS.highlights.set('remark-change', highlight);

        var removalGroups = deletionPositions(diff, baselineUnits, nextUnits);
        removalGroups.forEach(function (group) {
            var htmlText = group.units.map(function (unit) { return unit.key; }).join('');
            var marker = markerFor(group.units[0], group.units.length, htmlText);
            var content = document.getElementById('content');
            var anchor = group.afterNewIndex >= 0 && nextUnits[group.afterNewIndex] ? nextUnits[group.afterNewIndex].node : null;
            if (marker.tagName === 'LI' && anchor && anchor.parentElement && /^(UL|OL)$/.test(anchor.parentElement.tagName)) {
                anchor.parentElement.insertBefore(marker, anchor.nextSibling);
            } else if (marker.tagName === 'TR' && anchor && anchor.parentElement) {
                anchor.parentElement.insertBefore(marker, anchor.nextSibling);
            } else {
                if (marker.tagName === 'LI' || marker.tagName === 'TR') {
                    var div = document.createElement('div');
                    div.className = marker.className;
                    while (marker.firstChild) div.appendChild(marker.firstChild);
                    marker = div;
                }
                content.insertBefore(marker, anchor ? anchor.nextSibling : content.firstChild);
            }
        });
        var changedIndexes = diff.inserted.concat(diff.modified.map(function (x) { return x.newIndex; })).sort(function (a, b) { return a - b; });
        var places = removalGroups.length;
        var previous = -10;
        changedIndexes.forEach(function (index) {
            if (index > previous + 1) places += 1;
            previous = index;
        });
        makeBar(places);
        return { added: diff.inserted.length, modified: diff.modified.length, removed: diff.removed.length, places: places, diffMilliseconds: 0 };
    }

    var changeIndex = -1;
    function changeTargets() {
        return Array.prototype.slice.call(document.querySelectorAll('.diff-added,.diff-modified,.diff-deletion'));
    }
    function scrollToChange(delta) {
        var targets = changeTargets();
        if (!targets.length) return;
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

    function setBaseline(html) {
        baselineHTML = html || '';
        baselineUnits = parseUnits(baselineHTML);
    }
    function confirmChanges() {
        setBaseline(currentHTML);
        clearDecorations();
    }
    function headingsWithChanges() {
        var headings = Array.prototype.slice.call(document.querySelectorAll('h1,h2,h3,h4,h5,h6'));
        return headings.map(function (heading, index) {
            var level = Number(heading.tagName[1]);
            var node = heading.nextElementSibling;
            var changed = heading.classList.contains('diff-added') || heading.classList.contains('diff-modified');
            while (node && (!/^H[1-6]$/.test(node.tagName) || Number(node.tagName[1]) > level) && node !== headings[index + 1]) {
                if (node.matches && node.matches('.diff-added,.diff-modified,.diff-deletion')) changed = true;
                node = node.nextElementSibling;
            }
            return { text: heading.textContent, changed: changed };
        });
    }

    root.remarkDiff = { diffUnits: diffUnits, diffTokens: diffTokens, deletionPositions: deletionPositions, setBaseline: setBaseline, apply: apply, confirmChanges: confirmChanges, headingsWithChanges: headingsWithChanges };
    if (typeof module !== 'undefined') module.exports = root.remarkDiff;
}(typeof window !== 'undefined' ? window : globalThis));
