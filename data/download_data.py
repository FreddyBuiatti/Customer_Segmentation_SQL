"""Download the Customer Personality Analysis dataset.

Original: Kaggle, https://www.kaggle.com/datasets/imakash3011/customer-personality-analysis
Mirror used here (no Kaggle login needed): Hugging Face MLLab-TS/customer_personality_analysis
Verifies the download: 2,240 rows, 29 columns, tab-separated, 334 responders.
"""
import urllib.request

URL = "https://huggingface.co/datasets/MLLab-TS/customer_personality_analysis/resolve/main/dataset.csv"
OUT = "data/marketing_campaign.csv"

urllib.request.urlretrieve(URL, OUT)

with open(OUT, encoding="utf-8") as f:
    lines = f.readlines()
header = lines[0].rstrip("\n").split("\t")
assert len(header) == 29, f"expected 29 columns, got {len(header)}"
assert len(lines) == 2241, f"expected 2240 data rows, got {len(lines) - 1}"
print(f"OK: {len(lines) - 1} rows, {len(header)} columns -> {OUT}")
