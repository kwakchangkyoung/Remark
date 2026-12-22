#include "RemarkCMarkBridge.h"

#include <cmark-gfm-core-extensions.h>
#include <cmark-gfm-extension_api.h>
#include <cmark-gfm.h>

char *remark_render_gfm_html(const char *markdown, size_t length) {
    static const char *extension_names[] = {
        "table",
        "strikethrough",
        "autolink",
        "tagfilter",
        "tasklist"
    };
    const size_t extension_count = sizeof(extension_names) / sizeof(extension_names[0]);
    const int options = CMARK_OPT_SOURCEPOS | CMARK_OPT_UNSAFE | CMARK_OPT_FOOTNOTES;

    if (markdown == NULL) {
        return NULL;
    }

    cmark_gfm_core_extensions_ensure_registered();

    cmark_parser *parser = cmark_parser_new(options);
    if (parser == NULL) {
        return NULL;
    }

    for (size_t index = 0; index < extension_count; index += 1) {
        cmark_syntax_extension *extension = cmark_find_syntax_extension(extension_names[index]);
        if (extension != NULL) {
            cmark_parser_attach_syntax_extension(parser, extension);
        }
    }

    cmark_parser_feed(parser, markdown, length);
    cmark_node *document = cmark_parser_finish(parser);
    if (document == NULL) {
        cmark_parser_free(parser);
        return NULL;
    }

    char *html = cmark_render_html(document, options, cmark_parser_get_syntax_extensions(parser));
    cmark_node_free(document);
    cmark_parser_free(parser);
    return html;
}

void remark_free_html(char *html) {
    if (html == NULL) {
        return;
    }

    cmark_mem *allocator = cmark_get_default_mem_allocator();
    allocator->free(html);
}
