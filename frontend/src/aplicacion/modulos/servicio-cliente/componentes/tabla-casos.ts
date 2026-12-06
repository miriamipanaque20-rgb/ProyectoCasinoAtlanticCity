import { DatePipe } from '@angular/common';
import { Component, input } from '@angular/core';
import { RouterLink } from '@angular/router';
import { CasoResumen } from '../../../modelos/portal';
import { InsigniaEstado } from '../../../compartido/componentes/insignia-estado';

@Component({
  selector: 'app-tabla-casos',
  imports: [RouterLink, DatePipe, InsigniaEstado],
  template: `
    <div class="tabla-contenedor">
      <table class="tabla">
        <thead>
          <tr>
            <th scope="col">Caso</th>
            @if (mostrarCliente()) {
              <th scope="col">Cliente</th>
            }
            <th scope="col">Asunto</th>
            <th scope="col">Categoría</th>
            <th scope="col">Responsable</th>
            <th scope="col">Registro</th>
            <th scope="col">Estado</th>
          </tr>
        </thead>
        <tbody>
          @for (c of casos(); track c.id_incidencia) {
            <tr>
              <td class="sin-salto"><a [routerLink]="['/servicio-cliente/casos', c.id_incidencia]">{{ c.numero_caso }}</a></td>
              @if (mostrarCliente()) {
                <td>{{ c.cliente }}</td>
              }
              <td class="asunto">{{ c.asunto }}</td>
              <td>{{ c.categoria }}</td>
              <td>{{ c.responsable ?? 'Sin asignar' }}</td>
              <td class="sin-salto">{{ c.fecha_registro | date: 'd MMM y' }}</td>
              <td><app-insignia-estado [estado]="c.estado" /></td>
            </tr>
          }
        </tbody>
      </table>
    </div>
  `,
  styles: `.asunto { max-width: 28ch; }`,
})
export class TablaCasos {
  readonly casos = input.required<CasoResumen[]>();
  readonly mostrarCliente = input(true);
}
