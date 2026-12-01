# Cambios

## 1.2.0 - 2026-12-01
- **Nuevo: `Medir.cmd` e `Informe.cmd`** para comparar antes y después con datos reales.
  - Mide con PresentMon (Intel, código abierto): FPS promedio, 1 % low, 0.1 % low, tirones y carga de CPU/GPU por frame.
  - Mide el sistema en reposo: RAM, procesos, servicios y CPU.
  - Informe HTML con gráficos, modo claro/oscuro y un **veredicto calculado** que solo declara mejora si supera la variación normal entre pasadas.
  - PresentMon se descarga solo con permiso y se verifica su firma de Intel.
- Pruebas automáticas del cálculo de métricas y del veredicto (mejora real, sin cambio y empeoramiento).

## 1.1.0 - 2026-12-01
- **Nuevo: elegir el disco del archivo de paginación.** La app detecta los discos (NVMe, SATA, HDD, USB), explica qué es la memoria virtual, recomienda el mejor y deja elegir. Solo permite SSD internos con espacio suficiente, deja un archivo pequeño en C: y nunca achica la paginación existente.
- Nuevas opciones: `-PaginacionDisco F:` y `-PaginacionAuto`.
- `Verificar` muestra la paginación por disco y sugiere moverla cuando conviene.
- **Corregido:** la paginación ahora se guarda en el respaldo y `Revertir` la restaura (en 1.0.0, `-PaginacionGB` no se revertía).
- **Corregido:** el plan de energía no se detectaba en Windows en español; los respaldos antiguos con ese problema se restauran bien.
- `Simular` indica cuántos cambios haría, o que el sistema ya está optimizado.

## 1.0.0 - 2026-12-01
Primera versión pública.
- `Optimizar`, `Simular`, `Verificar` y `Revertir`.
- Respaldo exacto de registro, servicios, tareas, plan de energía, hibernación y exclusiones de Defender.
- Punto de restauración automático.
- Opciones: `-ExcluirCarpetaJuegos`, `-PaginacionGB`, `-DesactivarVBS`, `-Desatendido`.
- Prueba automática en GitHub Actions: simular → optimizar → revertir.
