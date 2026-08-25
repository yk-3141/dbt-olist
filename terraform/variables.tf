variable "snowflake_organization_name" {
  description = "Snowflake account name (e.g. YOUR_ACCOUNT)"
  type        = string
}

variable "snowflake_account_name" {
    description = "Snowflake account name (e.g. YOUR_ACCOUNT)"
    type        = string
}

variable "snowflake_user" {
  description = "Snowflake user for Terraform"
  type        = string
}

variable "snowflake_private_key_path" {
    description = "Absolute path to the PKCS#8 private key"
    type        = string
}
