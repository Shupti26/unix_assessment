# UNIX Shell Scripting Variant-Calling Pipeline

## Overview
This repository contains an automated, stream-optimised, parameterised UNIX bash shell pipeline for genomic variant calling and genotype extraction. Developed for module MET994, the project demonstrates shell automation, temporary storage management, VCF parsing, and integrated Git version control.

## Repository Layout
.
├── pipeline.sh          # Executable parameterised pipeline script
├── report.md            # Extended Abstract Report (Markdown)
├── README.md            # Repository documentation
└── workflow_my_sample/  # Output directory
    ├── mapping/         # Sorted BAM and BAI index files
    ├── variants/        # Call VCF variant files
    └── results/         # Parsed genotype CSVs & ANNOVAR output

## Key Pipeline Modules

1. Parameterisation & Softcoding (pipeline.sh):
   - Replaces hardcoded values with positional arguments ($1 to $6) and default fallbacks to enable runtime dataset reusability.

2. Stream Optimisation & File Management:
   - Pipes bwa mem alignment directly into samtools view and samtools sort, avoiding uncompressed SAM disk writes.
   - Cleans up temporary .pileup and .av text files post-execution to preserve disk storage.

3. VCF Genotype Extraction:
   - Uses awk to parse column 10 of VarScan VCF outputs, extracting Chromosome, Position, Ref, Alt, and the sample Genotype (GT sub-field) into #CHROM,POS,REF,ALT,Sample1_genotype_info CSV layout.

4. Coverage Parameter Evaluation:
   - Executes VarScan across --min-coverage cutoffs (2, 3, 4, 6, 8) and compares variant output records using diff.

## Quick Start & Execution
chmod +x pipeline.sh
./pipeline.sh

## Version Tracking
Development history is tracked using Git with atomic commits documenting parameterisation, streaming optimization, awk text processing, and diff comparative analysis.
