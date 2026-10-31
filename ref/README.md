# ref/

`single_cycle/` is a frozen copy of the working single-cycle RV32I CPU, taken
before the pipeline conversion started (the 13 files of `code/` at commit
664f973). Do not edit it.

It is the golden reference: while `code/` is turned into a pipelined CPU, the
same programs are run on both, and the final registers and data memory must
be identical.
