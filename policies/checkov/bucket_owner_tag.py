"""CKV_P10_3: every S3 bucket carries a non-empty Owner tag on the bucket itself.

provider default_tags are not enough on their own: a bucket copied into another
config without them would lose its owner. In a plan scan, tags_all also counts.
"""

import re

from checkov.common.models.enums import CheckCategories, CheckResult
from checkov.terraform.checks.resource.base_resource_check import BaseResourceCheck

try:
    from ._helpers import first
except ImportError:
    from _helpers import first

# Checkov sometimes leaves merge(...) unevaluated and hands over the text.
_OWNER_IN_TEXT = re.compile(r"""['"]?Owner['"]?\s*[:=]\s*['"]?([^'",}\s)]+)""")


def _owner(tags):
    if isinstance(tags, dict):
        value = tags.get("Owner")
        return value.strip() if isinstance(value, str) else None
    if isinstance(tags, str):
        match = _OWNER_IN_TEXT.search(tags)
        return match.group(1) if match else None
    return None


class S3BucketOwnerTag(BaseResourceCheck):
    def __init__(self) -> None:
        super().__init__(
            name="S3 buckets must have a non-empty Owner tag",
            id="CKV_P10_3",
            categories=[CheckCategories.CONVENTION],
            supported_resources=["aws_s3_bucket"],
        )

    def scan_resource_conf(self, conf):
        for key in ("tags", "tags_all"):
            if _owner(first(conf, key)):
                return CheckResult.PASSED
        return CheckResult.FAILED


check = S3BucketOwnerTag()
