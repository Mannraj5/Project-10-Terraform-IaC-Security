"""CKV_P10_2: every AWS provider block sets allowed_account_ids.

Without it, an apply run with the wrong profile signed in changes whichever
account that profile points at. With it, Terraform stops before calling AWS.
"""

from checkov.common.models.enums import CheckCategories, CheckResult
from checkov.terraform.checks.provider.base_check import BaseProviderCheck

try:
    from ._helpers import as_list, first
except ImportError:
    from _helpers import as_list, first


class ProviderAccountPinned(BaseProviderCheck):
    def __init__(self) -> None:
        super().__init__(
            name="AWS provider must set allowed_account_ids",
            id="CKV_P10_2",
            categories=[CheckCategories.GENERAL_SECURITY],
            supported_provider=["aws"],
        )

    def scan_provider_conf(self, conf):
        if "forbidden_account_ids" in conf and "allowed_account_ids" not in conf:
            return CheckResult.FAILED  # a deny list does not pin the account
        ids = [i for i in as_list(first(conf, "allowed_account_ids")) if i not in (None, "")]
        return CheckResult.PASSED if ids else CheckResult.FAILED


check = ProviderAccountPinned()
