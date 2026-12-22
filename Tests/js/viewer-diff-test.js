const assert = require('assert');
const { diffUnits, diffTokens, deletionPositions, countPlaces, tokenRangeParts } = require('../../Resources/viewer-diff-core.js');
const u = (type, key, text) => ({ type, key, text: text || key });
function run(a, b) { return diffUnits(a.map((x) => u('p', x)), b.map((x) => u('p', x))); }
let r = run(['a b c'], ['a b d']);
assert.equal(r.modified.length, 1);
assert.equal(diffTokens('a b c', 'a b d').changed.size > 0, true);
r = run(['a', 'b'], ['x', 'a', 'b']);
assert.deepStrictEqual([r.inserted.length, r.removed.length], [1, 0]);
r = run(['a', 'b', 'c'], ['a', 'c']);
assert.deepStrictEqual([r.inserted.length, r.removed.length], [0, 1]);
r = run(['a', 'b', 'c'], ['b', 'a', 'c']);
assert.equal(r.inserted.length + r.removed.length > 0, true);
r = diffUnits([u('li/ul', 'a')], [u('li/ul', 'a'), u('li/ul', 'b')]);
assert.equal(r.inserted.length, 1);
r = diffUnits([u('tr/table', 'a b')], [u('tr/table', 'a c')]);
assert.equal(r.modified.length, 1);
r = run(['a'], ['a', 'b']);
assert.equal(r.inserted.length, 1);
r = run(['a b'], ['a b']);
assert.equal(r.inserted.length + r.removed.length + r.modified.length, 0);
r = diffUnits([], [u('p', 'x')]);
assert.equal(r.inserted.length, 1);
r = diffUnits([u('p', 'x')], []);
assert.equal(r.removed.length, 1);
const many = Array.from({ length: 2100 }, (_, i) => u('p', 'x' + i));
r = diffUnits(many, many.slice().reverse());
assert.equal(typeof r.capped, 'boolean');
const baseUnits = [u('p', 'a'), u('p', 'b'), u('p', 'c'), u('p', 'd')];
const nextUnits = [u('p', 'a'), u('p', 'd')];
r = diffUnits(baseUnits, nextUnits);
let positions = deletionPositions(r, baseUnits, nextUnits);
assert.deepStrictEqual(positions.map((group) => [group.start, group.end, group.afterNewIndex]), [[1, 2, 0]]);
positions = deletionPositions(diffUnits([u('p', 'x'), u('p', 'a')], [u('p', 'a')]), [u('p', 'x'), u('p', 'a')], [u('p', 'a')]);
assert.equal(positions[0].afterNewIndex, -1);

r = countPlaces(
    { inserted: [10], modified: [{ newIndex: 1 }] },
    [{ afterNewIndex: 9 }]
);
assert.equal(r, 2);
r = countPlaces(
    { inserted: [4], modified: [{ newIndex: 5 }] },
    []
);
assert.equal(r, 1);
r = countPlaces(
    { inserted: [], modified: [] },
    [{ afterNewIndex: 1 }, { afterNewIndex: 4 }]
);
assert.equal(r, 2);

const pieces = [
    { text: '굵은', start: 0, end: 2 },
    { text: '글씨', start: 2, end: 4 },
    { text: ' 입니다', start: 4, end: 8 }
];
let parts = tokenRangeParts(pieces, new Set([0]));
assert.deepStrictEqual(parts, [[
    { pieceIndex: 0, start: 0, end: 2 },
    { pieceIndex: 1, start: 0, end: 2 }
]]);
parts = tokenRangeParts(pieces, new Set([1]));
assert.deepStrictEqual(parts, [[{ pieceIndex: 2, start: 1, end: 4 }]]);

r = diffUnits(
    [u('p', 'old-a', 'aaa shared x'), u('p', 'old-b', 'bbb shared x')],
    [u('p', 'new-b', 'bbb shared y'), u('p', 'new-a', 'aaa shared y')]
);
const byOld = r.modified.slice().sort((x, y) => x.oldIndex - y.oldIndex);
assert.equal(byOld.every((pair, index) => index === 0 || pair.newIndex > byOld[index - 1].newIndex), true);
assert.equal(new Set(r.modified.map((pair) => pair.newIndex)).size, r.modified.length);

console.log('viewer-diff tests passed');
