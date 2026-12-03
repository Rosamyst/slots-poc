variable "subscription_id" {
  type        = string
  default     = null
  description = "Azure subscription ID. Leave null to use ARM_SUBSCRIPTION_ID."
}

variable "prefix" {
  type        = string
  default     = "slotspoc"
  description = "Short lowercase prefix used in resource names."
}

variable "location" {
  type    = string
  default = "centralindia"
}

variable "sku_name" {
  type        = string
  default     = "S1"
  description = "Deployment slots need Standard (S1+), Premium or Isolated. Basic/Free have no slots."
}
