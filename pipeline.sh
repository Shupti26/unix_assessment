#!/bin/bash
# ==============================================================================
# MET994 UNIX Assessment - Variant Calling Pipeline
# Script Name: pipeline.sh
# ==============================================================================

set -euo pipefail

# Task 1: Parameterisation & Softcoding
SAMPLE="${1:-my_sample}"
FASTQ1="${2:-data/SRR5252327_1.fastq.gz}"
FASTQ2="${3:-data/SRR5252327_2.fastq.gz}"
REF_FASTA="${4:-/mnt/clusters/sponsa/data/classdata/MET994/UNIX/resources/BWA/hg38.fasta}"
MIN_COVERAGE="${5:-8}"
ANNOVAR_DB="${6:-/mnt/clusters/sponsa/data/classdata/MET994/UNIX/resources/annovar/humandb}"

WORKDIR="workflow_${SAMPLE}"
mkdir -p "${WORKDIR}"/{mapping,variants,results}
LOGFILE="$(pwd)/${WORKDIR}/pipeline.log"

echo "=== Pipeline Started: $(date) ===" | tee -a "${LOGFILE}"

module load BWA SAMtools VarScan ANNOVAR

# Task 2: Alignment & Stream Processing (Removing SAM Intermediate Files)
echo "Running BWA alignment and direct SAM-to-BAM sorting stream..." | tee -a "${LOGFILE}"

bwa mem -R "@RG\tID:${SAMPLE}\tPL:illumina\tSM:${SAMPLE}" \
    "${REF_FASTA}" \
    "${FASTQ1}" \
    "${FASTQ2}" 2>> "${LOGFILE}" | \
    samtools view -b - | \
    samtools sort -o "${WORKDIR}/mapping/${SAMPLE}_sorted.bam" -

samtools index "${WORKDIR}/mapping/${SAMPLE}_sorted.bam"

# Variant Calling with VarScan
echo "Generating Pileup and calling variants..." | tee -a "${LOGFILE}"

samtools mpileup -B -f "${REF_FASTA}" "${WORKDIR}/mapping/${SAMPLE}_sorted.bam" \
    > "${WORKDIR}/variants/${SAMPLE}.pileup" 2>> "${LOGFILE}"

java -jar $EBROOTVARSCAN/VarScan.v2.4.4.jar mpileup2snp \
    "${WORKDIR}/variants/${SAMPLE}.pileup" \
    --min-coverage "${MIN_COVERAGE}" \
    --output-vcf 1 \
    > "${WORKDIR}/variants/${SAMPLE}_cov${MIN_COVERAGE}.vcf" 2>> "${LOGFILE}"

# Task 2 Clean-up: Remove temporary pileup text file
rm -f "${WORKDIR}/variants/${SAMPLE}.pileup"

# Task 3: Extract Genotype Information to CSV
echo "Extracting genotype information to CSV..." | tee -a "${LOGFILE}"

VCF_FILE="${WORKDIR}/variants/${SAMPLE}_cov${MIN_COVERAGE}.vcf"
CSV_OUT="${WORKDIR}/results/${SAMPLE}_cov${MIN_COVERAGE}_genotypes.csv"

awk 'BEGIN { FS="\t"; OFS="," }
/^##/ { next }
/^#CHROM/ { print "#CHROM","POS","REF","ALT",$10"_genotype_info"; next }
{
    split($10, gt_fields, ":");
    genotype = gt_fields;
    print $1, $2, $4, $5, genotype;
}' "${VCF_FILE}" > "${CSV_OUT}"

# Annotation with ANNOVAR
echo "Annotating variants with ANNOVAR..." | tee -a "${LOGFILE}"

convert2annovar.pl "${VCF_FILE}" \
    --format vcf4old \
    --includeinfo \
    > "${WORKDIR}/variants/${SAMPLE}.av" 2>> "${LOGFILE}"

annotate_variation.pl \
    --buildver hg38 \
    --geneanno \
    --dbtype knownGene \
    "${WORKDIR}/variants/${SAMPLE}.av" \
    "${ANNOVAR_DB}" \
    --outfile "${WORKDIR}/results/annovar_out" 2>> "${LOGFILE}"

rm -f "${WORKDIR}/variants/${SAMPLE}.av"

echo "=== Pipeline Finished Successfully: $(date) ===" | tee -a "${LOGFILE}"
