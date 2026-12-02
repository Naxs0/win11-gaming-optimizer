# Cambios

## 1.3.1 - 2026-12-02
- Botón "Sponsor" en GitHub y enlace a [Ko-fi](https://ko-fi.com/naxs0) en el README para apoyar el proyecto (opcional). El programa no muestra ningún mensaje de apoyo.

## 1.3.0 - 2026-12-02
- **Sin interrupciones en pleno juego:** mantener Shift, pulsarlo 5 veces o mantener Bloq Num ya no abre ventanas de accesibilidad. Solo se apaga el bit del atajo y se respeta el resto de la configuración.
- **"Finalizar tarea"** al hacer clic derecho en la barra de tareas.
- **Historial de actividad** desactivado (no se registra ni se sube).
- **Sin apps acompañantes** ni publicidad al conectar dispositivos.
- **WPBT desactivado:** el fabricante del PC no puede ejecutar programas desde la BIOS al arrancar.
- Todo se respalda y se revierte como el resto de los ajustes.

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
