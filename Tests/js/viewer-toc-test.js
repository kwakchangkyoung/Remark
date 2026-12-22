const assert = require('assert');
const { buildTocModel } = require('../../Resources/viewer-toc.js');

const model = buildTocModel([
    { type: 'heading', level: 1, text: '전체' },
    { type: 'task', checked: true },
    { type: 'heading', level: 2, text: '세부' },
    { type: 'task', checked: false },
    { type: 'task', checked: true },
    { type: 'heading', level: 1, text: '다음' },
    { type: 'task', checked: false }
]);
assert.equal(model.entries.length, 3);
assert.deepStrictEqual(model.entries.map((entry) => [entry.checked, entry.count]), [[2, 3], [1, 2], [0, 1]]);
assert.deepStrictEqual(model.total, { checked: 2, count: 4 });

const empty = buildTocModel([{ type: 'heading', level: 1, text: '제목' }]);
assert.equal(empty.total.count, 0);
assert.deepStrictEqual(empty.entries.map((entry) => entry.count), [0]);
console.log('viewer-toc tests passed');
