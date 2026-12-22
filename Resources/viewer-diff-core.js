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

    function countPlaces(diff, removalGroups) {
        var positions = (diff.inserted || []).concat((diff.modified || []).map(function (x) { return x.newIndex; }));
        (removalGroups || []).forEach(function (group) {
            positions.push(group.afterNewIndex + 1);
        });
        positions.sort(function (a, b) { return a - b; });
        var places = 0, previous = -10;
        positions.forEach(function (position) {
            if (position > previous + 1) places += 1;
            previous = Math.max(previous, position);
        });
        return places;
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

    function tokenRangeParts(pieces, changed) {
        var whole = pieces.map(function (piece) { return piece.text; }).join('');
        var ranges = [], tokenIndex = 0;
        var re = /[\p{L}\p{N}_]+|[^\s\p{L}\p{N}_]+/gu, match;
        while ((match = re.exec(whole))) {
            if (changed.has(tokenIndex)) {
                var tokenStart = match.index, tokenEnd = match.index + match[0].length, parts = [];
                pieces.forEach(function (piece, pieceIndex) {
                    if (tokenEnd <= piece.start || tokenStart >= piece.end) return;
                    parts.push({
                        pieceIndex: pieceIndex,
                        start: Math.max(tokenStart, piece.start) - piece.start,
                        end: Math.min(tokenEnd, piece.end) - piece.start
                    });
                });
                ranges.push(parts);
            }
            tokenIndex += 1;
        }
        return ranges;
    }

    function textForDiff(unit) {
        var text = unit.text || '';
        if (unit.type === 'blockquote') {
            text = text.replace(/^\s*\[!(NOTE|TIP|IMPORTANT|WARNING|CAUTION)\]\s*/i, '');
        }
        return text;
    }

    root.remarkDiffCore = {
        diffUnits: diffUnits,
        diffTokens: diffTokens,
        deletionPositions: deletionPositions,
        countPlaces: countPlaces,
        tokenRangeParts: tokenRangeParts,
        textForDiff: textForDiff
    };
    if (typeof module !== 'undefined') module.exports = root.remarkDiffCore;
}(typeof window !== 'undefined' ? window : globalThis));
