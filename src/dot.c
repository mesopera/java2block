#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "dot.h"
#include "blocks.h"
#include "tac.h"

static void escape(char *dst, const char *src, int dstsz) {
    int j = 0;
    for (int i = 0; src[i] && j < dstsz - 2; i++) {
        if (src[i] == '"' || src[i] == '\\' || src[i] == '<' || src[i] == '>' || src[i] == '{' || src[i] == '}' || src[i] == '|')
            dst[j++] = '\\';
        dst[j++] = src[i];
    }
    dst[j] = '\0';
}

static void write_instr_line(FILE *f, const TACInstr *i) {
    char buf[256];
    char tmp[256];

    if (strcmp(i->op, "label") == 0) {
        snprintf(tmp, sizeof(tmp), "%s:", i->arg1);
    } else if (strcmp(i->op, "goto") == 0) {
        snprintf(tmp, sizeof(tmp), "goto %s", i->arg1);
    } else if (strcmp(i->op, "return") == 0) {
        if (i->arg1[0]) snprintf(tmp, sizeof(tmp), "return %s", i->arg1);
        else            snprintf(tmp, sizeof(tmp), "return");
    } else if (strcmp(i->op, "=") == 0) {
        snprintf(tmp, sizeof(tmp), "%s = %s", i->result, i->arg1);
    } else if (strcmp(i->op,">")==0||strcmp(i->op,"<")==0||
               strcmp(i->op,">=")==0||strcmp(i->op,"<=")==0||
               strcmp(i->op,"==")==0||strcmp(i->op,"!=")==0) {
        snprintf(tmp, sizeof(tmp), "if %s %s %s goto %s",
                 i->arg1, i->op, i->arg2, i->result);
    } else {
        snprintf(tmp, sizeof(tmp), "%s = %s %s %s",
                 i->result, i->arg1, i->op, i->arg2);
    }
    escape(buf, tmp, sizeof(buf));
    fprintf(f, "%3d: %s\\l", i->line, buf);
}

void dot_generate(const char *dot_file, const char *png_file) {
    FILE *f = fopen(dot_file, "w");
    if (!f) { perror(dot_file); return; }

    fprintf(f, "digraph CFG {\n");
    fprintf(f, "    graph [fontname=\"Courier\", rankdir=TB, splines=ortho];\n");
    fprintf(f, "    node  [fontname=\"Courier\", fontsize=11, shape=rectangle, style=filled];\n");
    fprintf(f, "    edge  [fontname=\"Arial\",   fontsize=10];\n\n");

    for (int b = 0; b < block_count; b++) {
        BasicBlock *blk = &blocks[b];
        int is_entry = (b == 0);
        int is_exit  = (blk->num_succs == 0);

        /* node color */
        const char *fill  = "\"#FFFFFF\"";
        const char *peri  = "1";
        if (is_entry) { fill = "\"#D5E8F0\""; }
        if (is_exit)  { fill = "\"#F8CECC\""; peri = "2"; }

        fprintf(f, "    B%d [label=\"{B%d|", blk->id, blk->id);
        for (int k = blk->start; k <= blk->end; k++)
            write_instr_line(f, &tac_list[k]);
        fprintf(f, "}\", shape=record, fillcolor=%s, peripheries=%s];\n", fill, peri);
    }

    fprintf(f, "\n");

    /* edges */
    for (int b = 0; b < block_count; b++) {
        BasicBlock *blk = &blocks[b];
        for (int s = 0; s < blk->num_succs; s++) {
            const char *lbl   = blk->edge_label[s] == 1 ? "True" :
                                blk->edge_label[s] == 2 ? "False" : "";
            const char *color = blk->edge_label[s] == 1 ? "\"#00AA00\"" :
                                blk->edge_label[s] == 2 ? "\"#CC0000\"" : "\"#333333\"";
            fprintf(f, "    B%d -> B%d [label=\"%s\", color=%s, fontcolor=%s];\n",
                    blk->id, blk->succs[s], lbl, color, color);
        }
    }

    fprintf(f, "}\n");
    fclose(f);
    printf("DOT written to %s\n", dot_file);

    /* render */
    char cmd[512];
    snprintf(cmd, sizeof(cmd), "dot -Tpng \"%s\" -o \"%s\"", dot_file, png_file);
    int rc = system(cmd);
    if (rc == 0) printf("Diagram written to %s\n", png_file);
    else         fprintf(stderr, "Graphviz render failed (is 'dot' installed?)\n");
}
