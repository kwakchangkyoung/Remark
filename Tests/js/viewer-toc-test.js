const assert = require('assert');
const { buildTocModel, createTocVisibilityController, tocLayoutIsWide } = require('../../Resources/viewer-toc.js');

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

function makeVisibility(width, storedVisible) {
    const controller = createTocVisibilityController({ storedVisible });
    controller.setWidth(width);
    return controller;
}

assert.equal(tocLayoutIsWide(1219), false);
assert.equal(tocLayoutIsWide(1220), true);

let visibility = makeVisibility(925, true);
assert.deepStrictEqual(visibility.state(), {
    wide: false,
    storedVisible: true,
    overlayVisible: false,
    visible: false
});

assert.deepStrictEqual(visibility.toggle(), {
    wide: false,
    storedVisible: true,
    overlayVisible: true,
    visible: true
});
assert.equal(visibility.handleItemClick().visible, false);

visibility.toggle();
assert.equal(visibility.handleEscape(true).visible, true);
assert.equal(visibility.handleEscape(false).visible, false);

visibility.toggle();
assert.equal(visibility.handleOutsideClick().visible, false);
assert.equal(visibility.state().storedVisible, true);

visibility = makeVisibility(1220, true);
assert.equal(visibility.state().visible, true);
assert.equal(visibility.handleItemClick().visible, true);
assert.equal(visibility.handleOutsideClick().visible, true);
assert.equal(visibility.toggle().visible, false);
assert.equal(visibility.state().storedVisible, false);

visibility = makeVisibility(925, true);
assert.equal(visibility.state().visible, false);
assert.equal(visibility.setWidth(1220).visible, true);
assert.equal(visibility.setWidth(925).visible, false);
assert.equal(visibility.state().storedVisible, true);

visibility = makeVisibility(925, false);
visibility.toggle();
assert.equal(visibility.state().overlayVisible, true);
assert.equal(visibility.setWidth(1220).visible, false);
assert.equal(visibility.state().overlayVisible, false);

console.log('viewer-toc tests passed');
