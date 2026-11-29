"""CKV_P10_5: no resource overrides the Region to somewhere outside Sydney.

AWS provider v6 added a `region` argument to every regional resource, so a
single resource can now land in another Region even when the provider block is
pinned. CKV_P10_1 alone no longer covers data residency; this closes the gap.
"""

from checkov.common.models.enums import CheckCategories, CheckResult
from checkov.terraform.checks.resource.base_resource_check import BaseResourceCheck

try:
    from ._helpers import ALLOWED_REGION, first, is_unresolved
except ImportError:
    from _helpers import ALLOWED_REGION, first, is_unresolved


class ResourceRegionSydney(BaseResourceCheck):
    def __init__(self) -> None:
        super().__init__(
            name=f"Resources must not override the Region to anything but {ALLOWED_REGION}",
            id="CKV_P10_5",
            categories=[CheckCategories.GENERAL_SECURITY],
            supported_resources=["aws_*"],
        )

    def scan_resource_conf(self, conf):
        region = first(conf, "region")
        if region is None:
            return CheckResult.PASSED  # inherits the (pinned) provider Region
        if is_unresolved(region):
            return CheckResult.UNKNOWN
        return CheckResult.PASSED if region == ALLOWED_REGION else CheckResult.FAILED


check = ResourceRegionSydney()
