terraform {
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "=4.1.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.0"
    }
  }
}

provider "azurerm" {
  subscription_id = "4703bd53-3c63-41e6-a6c4-449c2503c455"
  client_id = "849baf81-1c08-4a56-bb2f-ca62e7604a32"
  client_secret = "var.client_secret"
  tenant_id = "c68f15d3-b098-484f-bcce-75b2d29d5f02"
  features {}
}

resource "azurerm_resource_group" "rg" {
  name     = "cis624group3"
  location = "northcentral US"
}

resource "azurerm_virtual_network" "vnet" {
  name                = "cis624-vnet"
  location            = azurerm_resource_group.rg.location
  resource_group_name = azurerm_resource_group.rg.name
  address_space       = ["10.0.0.0/16"]
}

resource "azurerm_subnet" "subnet" {
  name                 = "cis624-subnet"
  resource_group_name  = azurerm_resource_group.rg.name
  virtual_network_name = azurerm_virtual_network.vnet.name
  address_prefixes     = ["10.0.1.0/24"]
}

resource "azurerm_public_ip" "pip" {
  name                = "cis624-public-ip"
  location            = azurerm_resource_group.rg.location
  resource_group_name = azurerm_resource_group.rg.name
  allocation_method   = "Static"
  sku                 = "Standard"
}

resource "azurerm_network_interface" "nic" {
  name                = "cis624-nic"
  location            = azurerm_resource_group.rg.location
  resource_group_name = azurerm_resource_group.rg.name

  ip_configuration {
    name                          = "internal"
    subnet_id                     = azurerm_subnet.subnet.id
    private_ip_address_allocation = "Dynamic"
    public_ip_address_id          = azurerm_public_ip.pip.id
  }
}

resource "azurerm_network_security_group" "nsg" {
  name                = "cis624-nsg"
  location            = azurerm_resource_group.rg.location
  resource_group_name = azurerm_resource_group.rg.name

  security_rule {
    name                       = "SSH"
    priority                   = 100
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    destination_port_range     = "22"
    source_port_range          = "*"
    source_address_prefix      = "*"
    destination_address_prefix = "*"
  }

  security_rule {
    name                       = "Web"
    priority                   = 101
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    destination_port_range     = "8080"
    source_port_range          = "*"
    source_address_prefix      = "*"
    destination_address_prefix = "*"
  }
}

resource "azurerm_network_interface_security_group_association" "assoc" {
  network_interface_id      = azurerm_network_interface.nic.id
  network_security_group_id = azurerm_network_security_group.nsg.id
}

resource "random_password" "vm_password" {
  length  = 16
  special = true
}

resource "azurerm_linux_virtual_machine" "vm" {
  name                = "cis624-vm"
  resource_group_name = azurerm_resource_group.rg.name
  location            = azurerm_resource_group.rg.location
  size                = "Standard_B2s"

  admin_username = "ekeadqrn"
  admin_password = random_password.vm_password.result

  disable_password_authentication = false

  network_interface_ids = [
    azurerm_network_interface.nic.id
  ]

  os_disk {
    caching              = "ReadWrite"
    storage_account_type = "Standard_LRS"
  }

  source_image_reference {
    publisher = "Canonical"
    offer     = "0001-com-ubuntu-server-jammy"
    sku       = "22_04-lts"
    version   = "latest"
  }

  custom_data = base64encode(file("userdata.sh"))
}

resource "null_resource" "copy_csv" {
  depends_on = [azurerm_linux_virtual_machine.vm]

  provisioner "file" {
    source      = "students.csv"
    destination = "/home/ekeadqrn/web/students.csv"

    connection {
      type     = "ssh"
      user     = azurerm_linux_virtual_machine.vm.admin_username
      password = random_password.vm_password.result
      host     = azurerm_public_ip.pip.ip_address
    }
  }
}

output "public_ip" {
  value = azurerm_public_ip.pip.ip_address
}

output "vm_password" {
  value     = random_password.vm_password.result
  sensitive = true
}