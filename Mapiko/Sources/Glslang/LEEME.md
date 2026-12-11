# glslang (copiado)

Compilador de GLSL a SPIR-V de Khronos, versión 16.7.0 (github.com/KhronosGroup/glslang), con licencia
BSD de 3 cláusulas y otras libres (ver `LICENSE.txt`). Se copió solo lo que hace falta para compilar GLSL:

- `glslang/` sin HLSL y `SPIRV/` sin el optimizador de SPIRV-Tools.
- `StandAlone/DirStackFileIncluder.h`, que usa la interfaz de C.

Escritos aquí, porque en el original los genera CMake:

- `glslang/build_info.h`, con el número de versión.
- `glslang/OSDependent/ossource.cpp`, que reemplaza a los de Unix y Windows.
- `include/Glslang.h`, lo que ve Swift.

Para actualizar: copiar las mismas carpetas de la versión nueva y cambiar el número en `build_info.h`.
