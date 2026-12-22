(function (root) {
    'use strict';

    function matchBlocks(oldKeys, newKeys) {
        var prefix = 0;
        while (prefix < oldKeys.length && prefix < newKeys.length && oldKeys[prefix] === newKeys[prefix]) {
            prefix += 1;
        }

        var suffix = 0;
        while (
            suffix < oldKeys.length - prefix &&
            suffix < newKeys.length - prefix &&
            oldKeys[oldKeys.length - 1 - suffix] === newKeys[newKeys.length - 1 - suffix]
        ) {
            suffix += 1;
        }

        var oldMiddle = oldKeys.slice(prefix, oldKeys.length - suffix);
        var newMiddle = newKeys.slice(prefix, newKeys.length - suffix);
        var rows = oldMiddle.length + 1;
        var columns = newMiddle.length + 1;
        var table = new Array(rows);
        for (var row = 0; row < rows; row += 1) {
            table[row] = new Array(columns).fill(0);
        }

        for (var oldIndex = oldMiddle.length - 1; oldIndex >= 0; oldIndex -= 1) {
            for (var newIndex = newMiddle.length - 1; newIndex >= 0; newIndex -= 1) {
                if (oldMiddle[oldIndex] === newMiddle[newIndex]) {
                    table[oldIndex][newIndex] = table[oldIndex + 1][newIndex + 1] + 1;
                } else {
                    table[oldIndex][newIndex] = Math.max(table[oldIndex + 1][newIndex], table[oldIndex][newIndex + 1]);
                }
            }
        }

        var matches = [];
        for (var index = 0; index < prefix; index += 1) {
            matches.push({ oldIndex: index, newIndex: index });
        }

        var oldCursor = 0;
        var newCursor = 0;
        while (oldCursor < oldMiddle.length && newCursor < newMiddle.length) {
            if (oldMiddle[oldCursor] === newMiddle[newCursor]) {
                matches.push({ oldIndex: prefix + oldCursor, newIndex: prefix + newCursor });
                oldCursor += 1;
                newCursor += 1;
            } else if (table[oldCursor + 1][newCursor] >= table[oldCursor][newCursor + 1]) {
                oldCursor += 1;
            } else {
                newCursor += 1;
            }
        }
        for (var tail = 0; tail < suffix; tail += 1) {
            matches.push({
                oldIndex: oldKeys.length - suffix + tail,
                newIndex: newKeys.length - suffix + tail
            });
        }

        var matchedOld = new Set(matches.map(function (match) { return match.oldIndex; }));
        var matchedNew = new Set(matches.map(function (match) { return match.newIndex; }));
        return {
            matches: matches,
            removed: oldKeys.map(function (_, index) { return index; }).filter(function (index) { return !matchedOld.has(index); }),
            inserted: newKeys.map(function (_, index) { return index; }).filter(function (index) { return !matchedNew.has(index); })
        };
    }

    if (typeof module !== 'undefined') {
        module.exports = { matchBlocks: matchBlocks };
    }
    if (!root.document) {
        return;
    }

    var entries = [];
    var frontMatterHTML = '';

    function normalizedHTML(element) {
        var clone = element.cloneNode(true);
        var walker = document.createTreeWalker(clone, NodeFilter.SHOW_ELEMENT);
        clone.removeAttribute('data-sourcepos');
        var node;
        while ((node = walker.nextNode())) {
            node.removeAttribute('data-sourcepos');
        }
        return clone.outerHTML;
    }

    function canonicalHTML(html) {
        var template = document.createElement('template');
        template.innerHTML = html;
        return template.innerHTML;
    }

    function captureInitial() {
        var content = document.getElementById('content');
        entries = [];
        frontMatterHTML = '';
        var initialBodyHTML = '';
        Array.prototype.forEach.call(content.children, function (child) {
            if (child.classList && child.classList.contains('front-matter')) {
                frontMatterHTML = canonicalHTML(child.outerHTML);
            } else {
                entries.push({ node: child, key: normalizedHTML(child) });
                initialBodyHTML += child.outerHTML;
            }
        });
        if (root.remarkDiff) {
            root.remarkDiff.setBaseline(initialBodyHTML);
        }
    }

    function copySourcePositions(target, source) {
        if (target.nodeType === 1 && source.nodeType === 1) {
            if (source.hasAttribute('data-sourcepos')) {
                target.setAttribute('data-sourcepos', source.getAttribute('data-sourcepos'));
            } else {
                target.removeAttribute('data-sourcepos');
            }
        }
        var targetChildren = target.querySelectorAll('[data-sourcepos]');
        var sourceChildren = source.querySelectorAll('[data-sourcepos]');
        for (var index = 0; index < sourceChildren.length && index < targetChildren.length; index += 1) {
            targetChildren[index].setAttribute('data-sourcepos', sourceChildren[index].getAttribute('data-sourcepos'));
        }
    }

    function blockEntries(html) {
        var template = document.createElement('template');
        template.innerHTML = html;
        return Array.prototype.map.call(template.content.children, function (node) {
            return { node: node, key: normalizedHTML(node) };
        });
    }

    function viewportTop() {
        return window.scrollY + 72;
    }

    function update(bodyHTML, newFrontMatterHTML) {
        var content = document.getElementById('content');
        var nextEntries = blockEntries(bodyHTML || '');
        var result = matchBlocks(entries.map(function (entry) { return entry.key; }), nextEntries.map(function (entry) { return entry.key; }));
        var reusedByNewIndex = new Map();
        var oldByIndex = new Map();

        entries.forEach(function (entry, index) {
            oldByIndex.set(index, entry);
        });
        result.matches.forEach(function (match) {
            reusedByNewIndex.set(match.newIndex, oldByIndex.get(match.oldIndex));
        });

        var matchByOldIndex = new Map();
        result.matches.forEach(function (match) {
            matchByOldIndex.set(match.oldIndex, match);
        });
        var anchorLine = viewportTop();
        var anchor = null;
        entries.forEach(function (entry, oldIndex) {
            var match = matchByOldIndex.get(oldIndex);
            if (!match || anchor) {
                return;
            }
            var rect = entry.node.getBoundingClientRect();
            var absoluteTop = rect.top + window.scrollY;
            if (absoluteTop + rect.height > anchorLine) {
                anchor = { oldEntry: entry, node: null, top: rect.top };
            }
        });

        entries.forEach(function (entry, oldIndex) {
            if (!matchByOldIndex.has(oldIndex)) {
                entry.node.remove();
            }
        });

        var applied = [];
        var reference = content.firstElementChild;
        if (reference && reference.classList.contains('front-matter')) {
            reference = reference.nextElementSibling;
        }
        nextEntries.forEach(function (nextEntry, newIndex) {
            var reused = reusedByNewIndex.get(newIndex);
            var node;
            if (reused) {
                node = reused.node;
                copySourcePositions(node, nextEntry.node);
                while (reference && reference !== node) {
                    reference = reference.nextElementSibling;
                }
                if (reference === node) {
                    reference = reference.nextElementSibling;
                } else {
                    content.insertBefore(node, reference);
                }
            } else {
                node = nextEntry.node;
                root.remarkViewer.transformAlerts(node);
                content.insertBefore(node, reference);
            }
            applied.push({ node: node, key: nextEntry.key });
            if (anchor && reused === anchor.oldEntry) {
                anchor.node = node;
            }
        });

        var canonicalFrontMatter = canonicalHTML(newFrontMatterHTML || '');
        if (canonicalFrontMatter !== frontMatterHTML) {
            var existing = content.querySelector(':scope > .front-matter');
            if (existing) {
                existing.remove();
            }
            if (canonicalFrontMatter) {
                var template = document.createElement('template');
                template.innerHTML = newFrontMatterHTML;
                content.insertBefore(template.content.firstElementChild, content.firstChild);
            }
            frontMatterHTML = canonicalFrontMatter;
        }

        entries = applied;
        var diffStarted = performance.now();
        var changeStats = root.remarkDiff ? root.remarkDiff.apply(bodyHTML || '') : { added: 0, modified: 0, removed: 0, places: 0 };
        changeStats.diffMilliseconds = Math.round((performance.now() - diffStarted) * 100) / 100;
        var stats = {
            reused: result.matches.length,
            inserted: result.inserted.length,
            removed: result.removed.length,
            anchorDelta: 0,
            added: changeStats.added,
            modified: changeStats.modified,
            removed: changeStats.removed,
            places: changeStats.places,
            diff: changeStats.diffMilliseconds
        };
        var correctAnchor = function (attempt) {
            if (anchor && anchor.node) {
                window.scrollBy(0, anchor.node.getBoundingClientRect().top - anchor.top);
            }
            requestAnimationFrame(function () {
                var delta = anchor && anchor.node ? anchor.node.getBoundingClientRect().top - anchor.top : 0;
                if (Math.abs(delta) > 0.5 && attempt < 3) {
                    correctAnchor(attempt + 1);
                    return;
                }
                stats.anchorDelta = Math.round(delta * 100) / 100;
                window.webkit.messageHandlers.viewerUpdated.postMessage(stats);
            });
        };
        requestAnimationFrame(function () {
            correctAnchor(0);
        });
        return stats;
    }

    root.remarkViewerUpdate = {
        captureInitial: captureInitial,
        matchBlocks: matchBlocks,
        update: update,
        confirmChanges: function () {
            if (root.remarkDiff) root.remarkDiff.confirmChanges();
        }
    };
}(typeof window !== 'undefined' ? window : globalThis));
