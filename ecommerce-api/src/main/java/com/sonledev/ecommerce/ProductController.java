package com.sonledev.ecommerce;

import java.util.List;

import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
public class ProductController {

    record Product(int id, String name, long price) {}

    @GetMapping("/api/products")
    List<Product> products() {
        return List.of(new Product(1, "Bàn phím", 450_000), new Product(2, "Chuột", 220_000));
    }

    /** API cố ý chậm 800 ms để có cái mà nhìn thấy trên Prometheus. */
    @GetMapping("/api/report")
    String report() throws InterruptedException {
        Thread.sleep(800);
        return "ok";
    }
}
