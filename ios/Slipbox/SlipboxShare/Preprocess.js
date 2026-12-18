// Runs in the page when Slipbox is picked in Safari's share sheet: hands over the page's title, address and
// the selected text, so the quote and its source arrive together.
var SlipboxPreprocess = function() {};
SlipboxPreprocess.prototype = {
    run: function(args) {
        args.completionFunction({
            "title": document.title || "",
            "url": document.URL || "",
            "selection": (window.getSelection ? window.getSelection().toString() : "")
        });
    }
};
var ExtensionPreprocessingJS = new SlipboxPreprocess;
