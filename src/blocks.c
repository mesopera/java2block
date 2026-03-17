#include <stdio.h>
#include <string.h>
#include "blocks.h"
#include "tac.h"

BasicBlock blocks[MAX_BLOCKS];
int        block_count = 0;

/* returns the tac index (0-based) of the instruction labelled `label`, or -1 */
static int find_label(const char *label) {
    for (int i = 0; i < tac_count; i++)
        if (strcmp(tac_list[i].op, "label") == 0 &&
            strcmp(tac_list[i].arg1, label) == 0)
            return i;
    return -1;
}

static int is_jump(const TACInstr *i) {
    return strcmp(i->op, "goto")   == 0 ||
           strcmp(i->op, ">")      == 0 ||
           strcmp(i->op, "<")      == 0 ||
           strcmp(i->op, ">=")     == 0 ||
           strcmp(i->op, "<=")     == 0 ||
           strcmp(i->op, "==")     == 0 ||
           strcmp(i->op, "!=")     == 0 ||
           strcmp(i->op, "return") == 0;
}

static int is_condjump(const TACInstr *i) {
    return strcmp(i->op, ">")  == 0 || strcmp(i->op, "<")  == 0 ||
           strcmp(i->op, ">=") == 0 || strcmp(i->op, "<=") == 0 ||
           strcmp(i->op, "==") == 0 || strcmp(i->op, "!=") == 0;
}

void blocks_build(void) {
    if (tac_count == 0) return;

    /* --- Step 1: mark leaders (0-based indices) --- */
    char is_leader[MAX_TAC];
    memset(is_leader, 0, sizeof(is_leader));

    is_leader[0] = 1;   /* first instruction is always a leader */

    for (int i = 0; i < tac_count; i++) {
        TACInstr *instr = &tac_list[i];

        if (is_condjump(instr)) {
            /* target of conditional jump is a leader */
            int t = find_label(instr->result);
            if (t >= 0) is_leader[t] = 1;
            /* instruction after conditional jump is a leader */
            if (i + 1 < tac_count) is_leader[i + 1] = 1;
        }
        else if (strcmp(instr->op, "goto") == 0) {
            int t = find_label(instr->arg1);
            if (t >= 0) is_leader[t] = 1;
            if (i + 1 < tac_count) is_leader[i + 1] = 1;
        }
        else if (strcmp(instr->op, "return") == 0) {
            if (i + 1 < tac_count) is_leader[i + 1] = 1;
        }
    }

    /* --- Step 2: partition into blocks --- */
    block_count = 0;
    for (int i = 0; i < tac_count; i++) {
        if (!is_leader[i]) continue;
        if (block_count >= MAX_BLOCKS) { fprintf(stderr, "Too many blocks\n"); break; }
        BasicBlock *b = &blocks[block_count++];
        memset(b, 0, sizeof(*b));
        b->id    = block_count;   /* 1-based */
        b->start = i;
        /* find end: next leader or last instruction */
        b->end = tac_count - 1;
        for (int j = i + 1; j < tac_count; j++) {
            if (is_leader[j]) { b->end = j - 1; break; }
        }
    }

    /* --- Step 3: determine successor edges --- */
    for (int b = 0; b < block_count; b++) {
        BasicBlock *blk  = &blocks[b];
        TACInstr   *last = &tac_list[blk->end];
        blk->num_succs   = 0;

        if (is_condjump(last)) {
            /* True edge: target label */
            int t = find_label(last->result);
            if (t >= 0) {
                int succ_id = block_of_line(tac_list[t].line);
                if (succ_id > 0) {
                    blk->succs[blk->num_succs]      = succ_id;
                    blk->edge_label[blk->num_succs] = 1; /* True */
                    blk->num_succs++;
                }
            }
            /* False edge: fall-through to next block */
            if (b + 1 < block_count) {
                blk->succs[blk->num_succs]      = blocks[b + 1].id;
                blk->edge_label[blk->num_succs] = 2; /* False */
                blk->num_succs++;
            }
        }
        else if (strcmp(last->op, "goto") == 0) {
            int t = find_label(last->arg1);
            if (t >= 0) {
                int succ_id = block_of_line(tac_list[t].line);
                if (succ_id > 0) {
                    blk->succs[blk->num_succs]      = succ_id;
                    blk->edge_label[blk->num_succs] = 0; /* unconditional */
                    blk->num_succs++;
                }
            }
        }
        else if (strcmp(last->op, "return") != 0) {
            /* fall-through */
            if (b + 1 < block_count) {
                blk->succs[blk->num_succs]      = blocks[b + 1].id;
                blk->edge_label[blk->num_succs] = 0;
                blk->num_succs++;
            }
        }
        /* return / no successor = exit block */
    }
}

int block_of_line(int tac_line) {
    /* tac_line is 1-based; tac_list index is 0-based */
    int idx = tac_line - 1;
    for (int b = 0; b < block_count; b++)
        if (idx >= blocks[b].start && idx <= blocks[b].end)
            return blocks[b].id;
    return 0;
}

void blocks_print(void) {
    printf("\n--- Basic Blocks ---\n");
    for (int b = 0; b < block_count; b++) {
        BasicBlock *blk = &blocks[b];
        printf("B%d  lines %d-%d  succs:", blk->id,
               tac_list[blk->start].line, tac_list[blk->end].line);
        for (int s = 0; s < blk->num_succs; s++) {
            const char *lbl = blk->edge_label[s] == 1 ? "(T)" :
                              blk->edge_label[s] == 2 ? "(F)" : "";
            printf(" B%d%s", blk->succs[s], lbl);
        }
        printf("\n");
    }
}
