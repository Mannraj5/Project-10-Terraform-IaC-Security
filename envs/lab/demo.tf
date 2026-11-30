# A bucket for sharing files, built from the hardened module: private (public access
# blocked, ACLs off), TLS only, encrypted, versioned, with an Owner tag. Files are
# shared with presigned URLs that expire, not by making the bucket public.

module "shared_files" {
  source = "../../modules/secure-bucket"

  name_prefix         = "p10-shared-files-"
  owner               = var.owner
  purpose             = "Files shared through presigned URLs"
  expire_current_days = 7
  noncurrent_days     = 1
  force_destroy       = true # lab: destroyed at the end of every session
}
