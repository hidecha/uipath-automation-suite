# Automation Suite on Linux (Azure VM)
terraform {
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 4.0"
    }
  }
}

provider "azurerm" {
  features {}
}

resource "azurerm_resource_group" "resource_group" {
  name     = var.rg_name
  location = var.location
  tags     = var.tags

  # Tags may be added by Azure Policy (e.g. DateCreated / ExpiryDate).
  # var.tags is applied only when the resource group is created.
  lifecycle {
    ignore_changes = [tags]
  }
}
