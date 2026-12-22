const assert = require('assert');
const { findSearchMatches } = require('../../Resources/viewer-search.js');

assert.deepStrictEqual(findSearchMatches('Apple 사과 apple', 'apple'), [
    { start: 0, end: 5 },
    { start: 9, end: 14 }
]);
assert.deepStrictEqual(findSearchMatches('사과와 배와 사과', '사과'), [
    { start: 0, end: 2 },
    { start: 7, end: 9 }
]);
assert.deepStrictEqual(findSearchMatches('aaaa', 'aa'), [
    { start: 0, end: 2 },
    { start: 2, end: 4 }
]);
assert.deepStrictEqual(findSearchMatches('abc', ''), []);
assert.deepStrictEqual(findSearchMatches('abc', 'z'), []);
console.log('viewer-search tests passed');
