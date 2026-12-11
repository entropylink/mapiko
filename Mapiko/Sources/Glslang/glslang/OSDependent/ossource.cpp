// Reemplaza a Unix/ossource.cpp y Windows/ossource.cpp del original: lo único que queda ahí es un contador
// de memoria para depurar, y así el mismo archivo sirve en el iPad, en la Mac y en Windows.
#include "osinclude.h"

namespace glslang {

void OS_DumpMemoryCounters() {}

} // end namespace glslang
