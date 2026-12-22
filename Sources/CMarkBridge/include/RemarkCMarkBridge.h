#ifndef REMARK_CMARK_BRIDGE_H
#define REMARK_CMARK_BRIDGE_H

#include <stddef.h>

#ifdef __cplusplus
extern "C" {
#endif

char *remark_render_gfm_html(const char *markdown, size_t length);
void remark_free_html(char *html);

#ifdef __cplusplus
}
#endif

#endif
