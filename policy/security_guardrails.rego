package main

import rego.v1

# Regla 1: Prohibir contenedores en modo privilegiado
deny contains msg if {
    some name, service in input.services
    service.privileged == true
    msg := sprintf("SEGURIDAD: El servicio '%s' no puede ejecutarse en modo privileged.", [name])
}

# Regla 2: Exigir límites de memoria para evitar agotamiento de recursos (DoS)
deny contains msg if {
    some name, service in input.services
    not service.deploy.resources.limits.memory
    msg := sprintf("DISPONIBILIDAD: El servicio '%s' debe definir un límite de memoria explícito.", [name])
}

# Regla 3: Prohibir exposición directa del puerto SSH (22) en puertos publicados
deny contains msg if {
    some name, service in input.services
    some port in service.ports
    contains(port, ":22")
    msg := sprintf("PERÍMETRO: El servicio '%s' expone el puerto 22 directamente.", [name])
}
