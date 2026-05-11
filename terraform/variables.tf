variable "subscription_id" {
  description = "Azure Subscription ID"
  type        = string
}

variable "environment" {
  description = "Deployment environment (dev, staging, prod)"
  type        = string
  default     = "dev"
}

variable "location" {
  description = "Azure region"
  type        = string
  default     = "swedencentral"
}

variable "project" {
  description = "Project name used as a prefix for resource naming"
  type        = string
  default     = "kapp"
}

variable "aks_node_count" {
  description = "Initial number of nodes in the system node pool"
  type        = number
  default     = 2
}

variable "aks_node_vm_size" {
  description = "VM SKU for the AKS system node pool"
  type        = string
  default     = "Standard_D2s_v5"
}

variable "aks_kubernetes_version" {
  description = "Kubernetes version for the AKS cluster"
  type        = string
  default     = "1.31"
}
