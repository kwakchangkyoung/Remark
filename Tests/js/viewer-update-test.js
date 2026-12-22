const assert = require('assert');
const { matchBlocks } = require('../../Resources/viewer-update.js');

let result = matchBlocks(['a', 'b', 'c'], ['a', 'b', 'c']);
assert.deepStrictEqual(result.matches.length, 3);
assert.deepStrictEqual(result.inserted, []);
assert.deepStrictEqual(result.removed, []);

result = matchBlocks(['a', 'b', 'c'], ['a', 'x', 'b', 'c']);
assert.deepStrictEqual(result.inserted, [1]);
assert.deepStrictEqual(result.removed, []);
assert.deepStrictEqual(result.matches.length, 3);

result = matchBlocks(['a', 'b', 'c'], ['a', 'c']);
assert.deepStrictEqual(result.inserted, []);
assert.deepStrictEqual(result.removed, [1]);
assert.deepStrictEqual(result.matches.length, 2);

result = matchBlocks(['a', 'b', 'c', 'd'], ['a', 'x', 'c', 'y']);
assert.deepStrictEqual(result.inserted, [1, 3]);
assert.deepStrictEqual(result.removed, [1, 3]);
assert.deepStrictEqual(result.matches.map((match) => [match.oldIndex, match.newIndex]), [[0, 0], [2, 2]]);

console.log('viewer-update matching tests passed');
