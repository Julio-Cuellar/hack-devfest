package mx.boveda.backend.orders;

import java.util.List;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

public interface OrderEventRepository extends JpaRepository<OrderEvent, UUID> {

    /** Eventos de una orden; el servicio los ordena por fecha con desempate estable. */
    @Query("select e from OrderEvent e where e.order.id = :orderId and e.order.organizationId = :organizationId")
    List<OrderEvent> findByOrderId(@Param("orderId") UUID orderId, @Param("organizationId") UUID organizationId);
}
