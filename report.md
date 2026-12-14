# Design, Optimization, and Evaluation of a Parameterised Variant-Calling Pipeline

## Abstract
Reproducibility and storage efficiency are fundamental principles in bioinformatics pipeline automation. This report evaluates a refactored UNIX bash shell pipeline for genomic variant calling, integrated with Git version control. The updated workflow replaces hardcoded file dependencies with positional command-line parameters, eliminates intermediate Sequence Alignment Map (SAM) file disk I/O via direct UNIX piping, parses sample genotypes from Variant Call Format (VCF) records into CSV, and evaluates minimum coverage thresholds using the diff utility.

## 1. Pipeline Parameterisation & Softcoding
In UNIX shell scripting, hardcoding refers to embedding fixed variable values, file paths, or absolute directories directly within code. While hardcoding is appropriate for static resources, it severely restricts script reusability when processing variable runtime datasets. Conversely, softcoding determines run-specific parameters dynamically at execution time.

The initial lecture script contained hardcoded variables (SAMPLE=my_sample, fixed reference paths, and explicit input FASTQ filenames). To make the workflow generic, pipeline.sh was refactored using shell parameter expansions with fallback defaults:
SAMPLE="${1:-my_sample}"
FASTQ1="${2:-data/SRR5252327_1.fastq.gz}"
MIN_COVERAGE="${5:-8}"
This enables execution across arbitrary samples and coverage cutoffs without modifying the underlying script source code.

## 2. Stream Processing & Intermediate File Management
Bioinformatics pipelines frequently generate massive temporary files that consume unnecessary disk space. The alignment stage using bwa mem originally wrote uncompressed SAM text output directly to storage.

To optimize storage and reduce disk I/O overhead, pipeline.sh connects standard output (STDOUT) from bwa mem directly into samtools view (converting SAM to binary BAM format) and streams directly into samtools sort using standard UNIX pipes (|):
bwa mem -R "@RG\tID:${SAMPLE}\tPL:illumina\tSM:${SAMPLE}" "${REF_FASTA}" "${FASTQ1}" "${FASTQ2}" | samtools view -b - | samtools sort -o "${WORKDIR}/mapping/${SAMPLE}_sorted.bam" -

This pipe stream eliminates SAM disk writes entirely. Furthermore, temporary text files generated downstream (.pileup and ANNOVAR .av files) are explicitly deleted (rm -f) upon task completion, retaining only essential final outputs (.bam, .bai, .vcf, .csv).

## 3. VCF Genotype Information Extraction
The VarScan variant caller outputs variant statistics in VCF format. Standard text-extraction pipelines (grep -v "^##" | cut -f1,2,4,5) extract chromosome, position, reference, and alternative alleles, but omit sample genotypes.

Per VCF specifications, sample genotype data resides in column 10, stored as the first colon-separated sub-field (GT, e.g., 0/1 for heterozygous, 1/1 for homozygous alternative). A custom awk script was constructed to parse column 10, format the output header as #CHROM,POS,REF,ALT,Sample1_genotype_info, and split fields by colons:

awk 'BEGIN { FS="\t"; OFS="," }
/^##/ { next }
/^#CHROM/ { print "#CHROM","POS","REF","ALT",$10"_genotype_info"; next }
{
    split($10, gt_fields, ":");
    print $1, $2, $4, $5, gt_fields[3];
}' sample.vcf > snps_genotype.csv

This produces a clean CSV structure suitable for downstream analytical tools.

## 4. Coverage Threshold Analysis & Diff Evaluation
To assess the impact of read depth cutoffs on variant discovery, VarScan mpileup2snp was executed across --min-coverage settings of 2, 3, 4, 6, and 8. The UNIX diff tool was used to compare VCF records across parameter runs:

diff -u <(grep -v "^#" sample_cov2.vcf | cut -f1,2,4,5) <(grep -v "^#" sample_cov8.vcf | cut -f1,2,4,5)

### Key Findings & Observations:
1. Parameter Impact: Lowering --min-coverage from 8 down to 2 relaxed depth filtering, allowing genomic loci supported by fewer reads to be called as SNPs. This increased sensitivity but introduced potential sequencing noise.
2. diff Functionality: The diff utility compares text files line by line. Notation such as 3d2 indicates line 3 in the first file must be deleted to synchronize with line 2 of the second file, while 5a5 indicates line additions. In pipeline development, diff provides automated verification of output changes across parameter iterations.

## 5. Version Control & Reproducibility
The refactoring process was managed using Git. Atomic commits recorded each structural enhancement (parameterisation, stream piping, awk genotype parsing, and diff comparisons). Maintaining clear commit logs ensures complete auditability and computational reproducibility across environments.
