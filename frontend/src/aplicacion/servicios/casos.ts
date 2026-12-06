import { TipoCaso } from '../modelos/portal';

export interface NuevoCaso {
  tipo: TipoCaso;
  id_categoria: number;
  asunto: string;
  descripcion: string;
  archivos: File[];
}

/** Arma el multipart de un caso nuevo (cliente y Servicio al Cliente). */
export function formularioCaso(caso: NuevoCaso, extra: Record<string, string> = {}): FormData {
  const datos = new FormData();
  datos.set('tipo', caso.tipo);
  datos.set('id_categoria', String(caso.id_categoria));
  datos.set('asunto', caso.asunto);
  datos.set('descripcion', caso.descripcion);
  for (const [k, v] of Object.entries(extra)) datos.set(k, v);
  for (const archivo of caso.archivos) datos.append('archivos', archivo, archivo.name);
  return datos;
}
