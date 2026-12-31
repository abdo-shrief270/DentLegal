# ai-svc production image (PROJECT1_PLAN.md §8.3). Models are baked into the image so start-up needs no internet.
FROM python:3.15-slim AS base

ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    PIP_NO_CACHE_DIR=1 \
    HF_HOME=/opt/models/hf \
    CAMELTOOLS_DATA=/opt/models/camel

# OCR (S3.3, D6): Tesseract 5 with Arabic and English. tessdata_best can replace the default models later if the
# bake-off shows a gain on scanned case documents.
# docgen mode (APP_MODE=docgen, DENTAL_CONSENT_PLAN.md §11): WeasyPrint needs Pango and HarfBuzz's subsetter; DejaVu
# Sans is the fallback for the few characters the bundled Tajawal lacks (e.g. the Arabic decimal separator).
RUN apt-get update && apt-get install -y --no-install-recommends tesseract-ocr tesseract-ocr-ara tesseract-ocr-eng \
    libpango-1.0-0 libpangoft2-1.0-0 libharfbuzz-subset0 fonts-dejavu-core \
 && rm -rf /var/lib/apt/lists/*

WORKDIR /srv/ai

# Local stack (compose.yaml): no model weights, stand-in embedder/reranker, the code mounted, reload on change.
FROM base AS dev
COPY pyproject.toml ./
COPY app ./app
COPY config ./config
COPY fonts ./fonts
RUN pip install -e ".[dev]"
CMD ["uvicorn", "app.entry:app", "--host", "0.0.0.0", "--port", "8000", "--reload"]

FROM base AS prod
COPY pyproject.toml ./
COPY app ./app
COPY config ./config
# Tajawal (OFL, licence in fonts/OFL.txt) for docgen's PDFs; fonts are never fetched at runtime.
COPY fonts ./fonts
# The synthetic eval sets (repo-root tests/eval/datasets) for runs started from the dashboard. They live outside this build
# context, so the build passes them as a named context: --build-context evaldata=tests/eval/datasets (the workflows do).
COPY --from=evaldata . ./eval/datasets
# CPU-only PyTorch first: the default wheel pulls ~3 GB of CUDA libraries the VPS can't use.
# camel-kenlm (a camel-tools dependency) has no prebuilt wheel for this Python, so a compiler is installed for the
# build and removed in the same layer; the import check proves the result still loads without it.
RUN apt-get update && apt-get install -y --no-install-recommends build-essential cmake zlib1g-dev libbz2-dev liblzma-dev \
 && pip install torch --index-url https://download.pytorch.org/whl/cpu \
 && pip install ".[models]" \
 && apt-get purge -y --auto-remove build-essential cmake zlib1g-dev libbz2-dev liblzma-dev \
 && rm -rf /var/lib/apt/lists/* \
 && python -c "import kenlm, camel_tools, FlagEmbedding, torch"

# Weights: bge-m3 (~2.3 GB), bge-reranker-v2-m3 (~2.3 GB), CAMeL Arabic NER.
RUN python -c "from FlagEmbedding import BGEM3FlagModel, FlagReranker; BGEM3FlagModel('BAAI/bge-m3'); FlagReranker('BAAI/bge-reranker-v2-m3')"
# camel_data writes its catalogue into CAMELTOOLS_DATA and expects the folder to exist.
RUN mkdir -p "$CAMELTOOLS_DATA" && camel_data -i ner-arabert

# --create-home: camel_tools creates ~/.camel_tools on import (whatever CAMELTOOLS_DATA says); without a home the
# service fails at startup with "Permission denied: '/home/aisvc'" (the v1.0.0 deploy).
RUN useradd --system --create-home --uid 10001 aisvc && chown -R aisvc /srv/ai
USER aisvc

EXPOSE 8000
HEALTHCHECK --interval=30s --timeout=5s --start-period=180s CMD python -c "import os, urllib.request; urllib.request.urlopen('http://127.0.0.1:8000/' + ('health' if os.environ.get('APP_MODE') == 'docgen' else 'v1/health'), timeout=4)"
# Workers come from WEB_CONCURRENCY (uvicorn's default); each worker loads the models (~5 GB), so a shared host runs 1.
ENV WEB_CONCURRENCY=2
# APP_MODE picks the app (app/entry.py): unset is ai-svc as before; `docgen` is the Dental Consent OCR/PDF service,
# which loads no models (compose runs it with WEB_CONCURRENCY=1 and 768 MB).
CMD ["uvicorn", "app.entry:app", "--host", "0.0.0.0", "--port", "8000"]
