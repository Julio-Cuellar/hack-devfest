package mx.boveda.backend.suppliers;

/** Campos para solicitar el alta de un proveedor. */
public record CreateSupplierRequest(String name, String network, String asset, String registeredDestination) {
}
