(function () {
    'use strict';

    function hasHighlightAPI() {
        return typeof CSS !== 'undefined' && 'highlights' in CSS;
    }

    function postReady() {
        window.webkit.messageHandlers.viewerReady.postMessage({
            highlightSupport: hasHighlightAPI()
        });
    }

    if (document.readyState === 'loading') {
        document.addEventListener('DOMContentLoaded', postReady, { once: true });
    } else {
        postReady();
    }
}());
