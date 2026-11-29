"""CKV_P10_1: every AWS provider block is pinned to Sydney (ap-southeast-2).

A provider with no region falls back to AWS_REGION or the CLI profile, which
differs between machines, so a missing region fails too.
"""

from checkov.common.models.enums import CheckCategories, CheckResult
from checkov.terraform.checks.provider.base_check import BaseProviderCheck

try:
    from ._helpers import ALLOWED_REGION, first
except ImportError:  # loaded by Checkov as a top-level module
    from _helpers import ALLOWED_REGION, first


class ProviderRegionSydney(BaseProviderCheck):
    def __init__(self) -> None:
        super().__init__(
            name=f"AWS provider region must be {ALLOWED_REGION} (data residency)",
            id="CKV_P10_1",
            categories=[CheckCategories.GENERAL_SECURITY],
            supported_provider=["aws"],
        )

    def scan_provider_conf(self, conf):
        return CheckResult.PASSED if first(conf, "region") == ALLOWED_REGION else CheckResult.FAILED


check = ProviderRegionSydney()
