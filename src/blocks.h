#ifndef BLOCKS_H
#define BLOCKS_H

#include "tac.h"

#define MAX_BLOCKS 100
#define MAX_SUCCS  2

typedef struct {
    int id;                   /* 1-based block number */
    int start;                /* index into tac_list (0-based) */
    int end;                  /* inclusive */
    int succs[MAX_SUCCS];     /* successor block ids (0 = none) */
    int num_succs;
    /* edge labels: 0=unconditional, 1=True, 2=False */
    int edge_label[MAX_SUCCS];
} BasicBlock;

extern BasicBlock blocks[MAX_BLOCKS];
extern int        block_count;

void blocks_build(void);   /* call after TAC is complete */
void blocks_print(void);   /* stdout summary */

/* returns block id (1-based) that contains tac line (1-based), 0 if not found */
int  block_of_line(int tac_line);

#endif
