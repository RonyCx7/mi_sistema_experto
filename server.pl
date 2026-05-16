% =====================================================================
% SISTEMA EXPERTO: DIAGNÓSTICO DE PC
% Backend HTTP/JSON — SWI-Prolog
% =====================================================================
% Arquitectura: Servidor REST stateless con motor de inferencia por
%               descarte hacia atrás. Cada request del frontend envía
%               TODAS las respuestas acumuladas; el servidor carga la
%               memoria dinámica, evalúa y responde con la siguiente
%               pregunta o el diagnóstico final.
%
% Endpoints:
%   POST /api/diagnosticar  — Recibe respuestas, retorna pregunta/final
%   POST /api/reiniciar     — Limpia la memoria dinámica
%   GET  /api/fallas        — Lista todas las fallas (referencia)
% =====================================================================

:- use_module(library(http/thread_httpd)).
:- use_module(library(http/http_dispatch)).
:- use_module(library(http/http_json)).
:- use_module(library(http/http_cors)).
:- use_module(library(http/http_files)).

% --- CONFIGURACIÓN CORS (permite peticiones desde cualquier origen) ---
:- set_setting(http:cors, [*]).

% =====================================================================
% BASE DE CONOCIMIENTO — MATRIZ ESTRUCTURADA (10 FALLAS × 5 SÍNTOMAS)
% =====================================================================
% Formato: falla(Nombre, Gravedad, [s1, s2, s3, s4, s5], Solución).
%
% ┌───────┬────────────────────────────────┬──────────────────────┬──────────────────────┬──────────────────────┬──────────────────────┬──────────────────────┐
% │ ORDEN │ FALLA                          │ SÍNTOMA 1            │ SÍNTOMA 2            │ SÍNTOMA 3            │ SÍNTOMA 4            │ SÍNTOMA 5            │
% ├───────┼────────────────────────────────┼──────────────────────┼──────────────────────┼──────────────────────┼──────────────────────┼──────────────────────┤
% │   1   │ Nido de pacacas                │ ruidos_rascado       │ bichos_case          │ olor_guardado        │ telaranas            │ traba_calor          │
% │   2   │ Humedad por meterla a la pila  │ manchas_agua         │ letras_locas         │ uso_lavadero         │ tiro_humo            │ chasis_humedo        │
% │   3   │ Sobrecalentamiento             │ ventilador_ruidoso   │ apago_repentino      │ calor_excesivo       │ lentitud_extrema     │ pantallazo_azul      │
% │   4   │ Virus                          │ archivos_desaparecidos│ publicidad_emergente│ carpetas_ocultas     │ consumo_cpu_alto     │ cambio_idioma        │
% │   5   │ RAM dañada                     │ pitidos_cortos       │ no_arranca           │ reinicio_infinito    │ errores_memoria      │ pantalla_congelada   │
% │   6   │ Disco lleno                    │ poco_espacio         │ no_guarda            │ descarga_fallida     │ inicio_lento         │ sistema_pesado       │
% │   7   │ Problemas de Internet          │ no_navega            │ wifi_desconectado    │ ping_alto            │ cable_suelto         │ dns_error            │
% │   8   │ Fuente de poder dañada         │ olor_quemado         │ no_enciende          │ humo_negro           │ chispas_internas     │ cable_derretido      │
% │   9   │ Falla de Tarjeta Madre         │ capacitores_inflados │ usb_no_funciona      │ fecha_desconfigurada │ bios_no_carga        │ puerto_quemado       │
% │  10   │ Falla de Disco Duro            │ ruidos_clic          │ sectores_dañados     │ boot_error           │ archivos_corruptos   │ demora_lectura       │
% └───────┴────────────────────────────────┴──────────────────────┴──────────────────────┴──────────────────────┴──────────────────────┴──────────────────────┘
%
% REGLA DE VALIDACIÓN IMPRESA:
% Para disparar la falla N, el evaluador debe responder "si" a los 5
% síntomas de esa fila. Si responde "no" a CUALQUIERA de los 5, esa
% falla se descarta automáticamente y el motor pasa a la siguiente.
% Los 50 síntomas son completamente únicos (sin colisiones).
% =====================================================================

% --- FALLA 1: Nido de pacacas (Plaga de insectos) ---
% Validación: si, si, si, si, si a [ruidos_rascado, bichos_case, olor_guardado, telaranas, traba_calor]
falla('Nido de pacacas (Plaga de insectos)', 'Alta',
    [ruidos_rascado, bichos_case, olor_guardado, telaranas, traba_calor],
    'Su computadora tiene pacacas adentro, estimado. Por favor desconectela, llevela al patio para sopletearla y echele un su poquito de insecticida con cuidado o pongale un sompopito a cuidar.').

% --- FALLA 2: Humedad por meterla a la pila ---
% Validación: si, si, si, si, si a [manchas_agua, letras_locas, uso_lavadero, tiro_humo, chasis_humedo]
falla('Humedad por meterla a la pila', 'Critica',
    [manchas_agua, letras_locas, uso_lavadero, tiro_humo, chasis_humedo],
    '¡Por el amor de Dios, por favor no meta la computadora a la pila ni la limpie con el trapo de la cocina chorreando agua! Metala en un costal de arroz por tres dias a ver si Dios hace el milagro.').

% --- FALLA 3: Sobrecalentamiento ---
% Validación: si, si, si, si, si a [ventilador_ruidoso, apago_repentino, calor_excesivo, lentitud_extrema, pantallazo_azul]
falla('Sobrecalentamiento', 'Media',
    [ventilador_ruidoso, apago_repentino, calor_excesivo, lentitud_extrema, pantallazo_azul],
    'Limpie los ventiladores y cambie la pasta termica del procesador inmediatamente.').

% --- FALLA 4: Virus ---
% Validación: si, si, si, si, si a [archivos_desaparecidos, publicidad_emergente, carpetas_ocultas, consumo_cpu_alto, cambio_idioma]
falla('Virus', 'Media',
    [archivos_desaparecidos, publicidad_emergente, carpetas_ocultas, consumo_cpu_alto, cambio_idioma],
    'Realice un escaneo completo con un antivirus actualizado y elimine archivos temporales.').

% --- FALLA 5: RAM dañada ---
% Validación: si, si, si, si, si a [pitidos_cortos, no_arranca, reinicio_infinito, errores_memoria, pantalla_congelada]
falla('RAM danada', 'Alta',
    [pitidos_cortos, no_arranca, reinicio_infinito, errores_memoria, pantalla_congelada],
    'Limpie los contactos de los modulos RAM con un borrador de nata o reemplace el modulo defectuoso.').

% --- FALLA 6: Disco lleno ---
% Validación: si, si, si, si, si a [poco_espacio, no_guarda, descarga_fallida, inicio_lento, sistema_pesado]
falla('Disco lleno', 'Baja',
    [poco_espacio, no_guarda, descarga_fallida, inicio_lento, sistema_pesado],
    'Elimine archivos innecesarios, vacie la papelera y desinstale programas que no utilice.').

% --- FALLA 7: Problemas de Internet ---
% Validación: si, si, si, si, si a [no_navega, wifi_desconectado, ping_alto, cable_suelto, dns_error]
falla('Problemas de Internet', 'Baja',
    [no_navega, wifi_desconectado, ping_alto, cable_suelto, dns_error],
    'Reinicie el router, verifique el cable Ethernet y limpie la configuracion de DNS del sistema.').

% --- FALLA 8: Fuente de poder dañada ---
% Validación: si, si, si, si, si a [olor_quemado, no_enciende, humo_negro, chispas_internas, cable_derretido]
falla('Fuente de poder danada', 'Critica',
    [olor_quemado, no_enciende, humo_negro, chispas_internas, cable_derretido],
    'Sustituya la fuente de poder inmediatamente para evitar danos mayores a otros componentes.').

% --- FALLA 9: Falla de Tarjeta Madre ---
% Validación: si, si, si, si, si a [capacitores_inflados, usb_no_funciona, fecha_desconfigurada, bios_no_carga, puerto_quemado]
falla('Falla de Tarjeta Madre', 'Critica',
    [capacitores_inflados, usb_no_funciona, fecha_desconfigurada, bios_no_carga, puerto_quemado],
    'Falla de hardware mayor. Se requiere revision tecnica electronica o cambio de placa base.').

% --- FALLA 10: Falla de Disco Duro ---
% Validación: si, si, si, si, si a [ruidos_clic, sectores_dañados, boot_error, archivos_corruptos, demora_lectura]
falla('Falla de Disco Duro', 'Alta',
    [ruidos_clic, sectores_danados, boot_error, archivos_corruptos, demora_lectura],
    'Respalde su informacion de inmediato y reemplace el disco duro por una unidad de estado solido (SSD).').

% =====================================================================
% MAPEO DE SÍNTOMAS → TEXTO LEGIBLE (para preguntas al usuario)
% =====================================================================
% Cada átomo de síntoma tiene una pregunta en lenguaje natural.
% El frontend muestra este texto al usuario.

% Falla 1: Nido de pacacas
texto_sintoma(ruidos_rascado,  '¿Escucha ruidos de rascado o crujidos dentro del case?').
texto_sintoma(bichos_case,     '¿Ha visto insectos o bichos saliendo del case?').
texto_sintoma(olor_guardado,   '¿La computadora tiene un olor a guardado o humedad?').
texto_sintoma(telaranas,       '¿Hay telaranas visibles dentro del equipo?').
texto_sintoma(traba_calor,     '¿El equipo se traba frecuentemente y genera calor inusual?').

% Falla 2: Humedad por meterla a la pila
texto_sintoma(manchas_agua,    '¿Hay manchas de agua o marcas de humedad en el equipo?').
texto_sintoma(letras_locas,    '¿El teclado escribe letras al azar o caracteres incorrectos?').
texto_sintoma(uso_lavadero,    '¿El equipo estuvo cerca de la pila, lavadero o zona de agua?').
texto_sintoma(tiro_humo,       '¿El equipo tiro humo o vapor al encenderlo?').
texto_sintoma(chasis_humedo,   '¿El chasis o carcasa se siente humedo al tacto?').

% Falla 3: Sobrecalentamiento
texto_sintoma(ventilador_ruidoso, '¿El ventilador hace ruido excesivo o gira a maxima velocidad?').
texto_sintoma(apago_repentino,    '¿La computadora se apaga sola sin previo aviso?').
texto_sintoma(calor_excesivo,     '¿La base o zona del procesador esta extremadamente caliente?').
texto_sintoma(lentitud_extrema,   '¿La computadora se pone extremadamente lenta durante el uso?').
texto_sintoma(pantallazo_azul,    '¿Aparece la pantalla azul de la muerte (BSOD)?').

% Falla 4: Virus
texto_sintoma(archivos_desaparecidos, '¿Han desaparecido archivos o carpetas del equipo?').
texto_sintoma(publicidad_emergente,   '¿Aparecen ventanas de publicidad o pop-ups sin control?').
texto_sintoma(carpetas_ocultas,       '¿Las carpetas del USB o disco aparecen como ocultas?').
texto_sintoma(consumo_cpu_alto,       '¿El uso de CPU esta alto sin tener programas abiertos?').
texto_sintoma(cambio_idioma,          '¿El idioma del sistema o navegador cambio solo?').

% Falla 5: RAM dañada
texto_sintoma(pitidos_cortos,      '¿El equipo emite pitidos cortos al encender?').
texto_sintoma(no_arranca,          '¿La computadora no arranca ni muestra imagen?').
texto_sintoma(reinicio_infinito,   '¿El equipo se reinicia en un ciclo infinito?').
texto_sintoma(errores_memoria,     '¿Aparecen errores de memoria o "memory management"?').
texto_sintoma(pantalla_congelada,  '¿La pantalla se congela completamente sin responder?').

% Falla 6: Disco lleno
texto_sintoma(poco_espacio,     '¿El sistema indica que hay poco espacio en disco?').
texto_sintoma(no_guarda,        '¿No puede guardar archivos nuevos?').
texto_sintoma(descarga_fallida, '¿Las descargas fallan por falta de espacio?').
texto_sintoma(inicio_lento,     '¿El sistema tarda mucho en arrancar?').
texto_sintoma(sistema_pesado,   '¿El sistema se siente pesado al abrir programas?').

% Falla 7: Problemas de Internet
texto_sintoma(no_navega,          '¿No puede abrir paginas web en el navegador?').
texto_sintoma(wifi_desconectado,  '¿El WiFi se desconecta frecuentemente?').
texto_sintoma(ping_alto,          '¿La conexion tiene latencia alta o ping elevado?').
texto_sintoma(cable_suelto,       '¿El cable de red esta suelto o en mal estado?').
texto_sintoma(dns_error,          '¿Aparecen errores de DNS o "servidor no encontrado"?').

% Falla 8: Fuente de poder dañada
texto_sintoma(olor_quemado,      '¿Hay olor a quemado proveniente del equipo?').
texto_sintoma(no_enciende,       '¿El equipo no enciende en absoluto?').
texto_sintoma(humo_negro,        '¿Salio humo negro o gris de la fuente de poder?').
texto_sintoma(chispas_internas,  '¿Observo chispas dentro del equipo al conectarlo?').
texto_sintoma(cable_derretido,   '¿Algun cable de alimentacion esta derretido o danado?').

% Falla 9: Falla de Tarjeta Madre
texto_sintoma(capacitores_inflados, '¿Los capacitores de la placa madre estan inflados o reventados?').
texto_sintoma(usb_no_funciona,      '¿Los puertos USB dejaron de funcionar?').
texto_sintoma(fecha_desconfigurada, '¿La fecha y hora del sistema se desconfigura al reiniciar?').
texto_sintoma(bios_no_carga,        '¿La BIOS no carga o no muestra la pantalla de arranque?').
texto_sintoma(puerto_quemado,       '¿Algun puerto de la placa madre tiene marcas de quemadura?').

% Falla 10: Falla de Disco Duro
texto_sintoma(ruidos_clic,         '¿El disco duro hace ruidos de clic repetitivos?').
texto_sintoma(sectores_dañados,    '¿El sistema reporta sectores danados o errores de disco?').
texto_sintoma(boot_error,          '¿Aparece un error de arranque como "Boot Device Not Found"?').
texto_sintoma(archivos_corruptos,  '¿Hay archivos que no se pueden abrir o estan corruptos?').
texto_sintoma(demora_lectura,      '¿El disco tarda mucho en leer o copiar archivos?').

% =====================================================================
% MOTOR DE INFERENCIA — MEMORIA DINÁMICA Y DESCARTE
% =====================================================================
% Se usa respuesta/2 para almacenar temporalmente las respuestas del
% usuario durante una sesión de diagnóstico. Al ser stateless vía HTTP,
% las respuestas se cargan desde el JSON del request en cada petición.

:- dynamic respuesta/2.

% borrar_respuestas/0: Limpia toda la memoria dinámica de respuestas.
borrar_respuestas :-
    retractall(respuesta(_, _)).

% cargar_respuestas/1: Recibe un dict JSON con pares síntoma-respuesta
% y los almacena como hechos dinámicos respuesta(Atomo, si/no).
cargar_respuestas(Dict) :-
    dict_pairs(Dict, _, Pairs),
    maplist(cargar_par, Pairs).

cargar_par(Key-Value) :-
    (atom(Value) -> Atom = Value ; atom_string(Atom, Value)),
    assert(respuesta(Key, Atom)).

% =====================================================================
% LÓGICA DE DIAGNÓSTICO POR DESCARTE
% =====================================================================
% Una falla se diagnostica cuando TODOS sus 5 síntomas tienen
% respuesta "si". Una falla se descarta si CUALQUIERA de sus
% síntomas tiene respuesta "no".
%
% El motor busca la primera falla no eliminada y pregunta por su
% primer síntoma sin responder. Si todas las fallas están eliminadas
% y ninguna fue confirmada, se devuelve "falla no determinada".

% diagnostico_completo/3: Éxito si los 5 síntomas de una falla
% fueron respondidos "si".
diagnostico_completo(Falla, Grav, Sol) :-
    falla(Falla, Grav, Sintomas, Sol),
    todos_confirmados(Sintomas).

todos_confirmados([]).
todos_confirmados([S|Resto]) :-
    respuesta(S, si),
    todos_confirmados(Resto).

% falla_eliminada/1: Éxito si al menos un síntoma fue respondido "no".
falla_eliminada(Sintomas) :-
    member(S, Sintomas),
    respuesta(S, no), !.

% siguiente_pregunta/2: Busca el primer síntoma sin responder de la
% primera falla que aún no ha sido eliminada.
siguiente_pregunta(Atributo, Texto) :-
    falla(_, _, Sintomas, _),
    \+ falla_eliminada(Sintomas),
    member(Atributo, Sintomas),
    \+ respuesta(Atributo, _),
    texto_sintoma(Atributo, Texto), !.

% procesar_diagnostico/2: Lógica principal. Recibe el dict de
% respuestas y unifica Resultado con el JSON de salida.
procesar_diagnostico(Respuestas, Resultado) :-
    borrar_respuestas,
    cargar_respuestas(Respuestas),
    (   diagnostico_completo(Falla, Grav, Sol)
    ->  Resultado = json{tipo: "final", falla: Falla,
                         gravedad: Grav, solucion: Sol}
    ;   siguiente_pregunta(Atributo, Texto)
    ->  Resultado = json{tipo: "pregunta", atributo: Atributo,
                         texto: Texto}
    ;   Resultado = json{tipo: "final",
                         falla: "No determinada",
                         gravedad: "N/A",
                         solucion: "No se pudo determinar la falla con los sintomas proporcionados. Consulte a un tecnico especializado."}
    ).

% =====================================================================
% RUTAS HTTP (ENDPOINTS)
% =====================================================================

% --- Archivos estáticos (public/) ---
:- http_handler(root(.),
                http_reply_from_files('public', []),
                [prefix]).

% --- API endpoints ---
:- http_handler(root(api/diagnosticar), handle_diagnosticar,
                [methods([post, options])]).
:- http_handler(root(api/reiniciar),    handle_reiniciar,
                [methods([post, options])]).
:- http_handler(root(api/fallas),       handle_fallas,
                [methods([get, options])]).

% =====================================================================
% HANDLERS DE LA API
% =====================================================================

% --- POST /api/diagnosticar ---
% Recibe: { "respuestas": { "sintoma1": "si", "sintoma2": "no", ... } }
% Retorna: { "tipo": "pregunta", "atributo": "...", "texto": "..." }
%      o:  { "tipo": "final", "falla": "...", "gravedad": "...", "solucion": "..." }
handle_diagnosticar(Request) :-
    option(method(options), Request), !,
    cors_enable(Request, [methods([post])]),
    format('~n').
handle_diagnosticar(Request) :-
    cors_enable(Request, [methods([post])]),
    http_read_json_dict(Request, Data),
    (   get_dict(respuestas, Data, Respuestas)
    ->  true
    ;   Respuestas = json{}
    ),
    procesar_diagnostico(Respuestas, Resultado),
    reply_json_dict(Resultado).

% --- POST /api/reiniciar ---
% Limpia la memoria dinámica de respuestas.
% Retorna: { "status": "ok", "mensaje": "Memoria limpiada" }
handle_reiniciar(Request) :-
    option(method(options), Request), !,
    cors_enable(Request, [methods([post])]),
    format('~n').
handle_reiniciar(Request) :-
    cors_enable(Request, [methods([post])]),
    borrar_respuestas,
    reply_json_dict(json{status: "ok",
                         mensaje: "Memoria limpiada. Listo para nuevo diagnostico."}).

% --- GET /api/fallas ---
% Retorna la lista completa de fallas como referencia.
% Retorna: { "fallas": [ { "nombre": "...", "gravedad": "...", "sintomas": [...] }, ... ] }
handle_fallas(Request) :-
    option(method(options), Request), !,
    cors_enable(Request, [methods([get])]),
    format('~n').
handle_fallas(_Request) :-
    cors_enable,
    findall(
        json{nombre: Nombre, gravedad: Grav, sintomas: Sintomas},
        falla(Nombre, Grav, Sintomas, _),
        ListaFallas
    ),
    reply_json_dict(json{fallas: ListaFallas}).

% =====================================================================
% ARRANQUE DEL SERVIDOR
% =====================================================================
% Uso: ?- iniciar_servidor.       (puerto 8080 por defecto)
%      ?- iniciar_servidor(3000). (puerto personalizado)

iniciar_servidor :-
    iniciar_servidor(8080).

iniciar_servidor(Puerto) :-
    http_server(http_dispatch, [port(Puerto)]),
    format('~n=== SISTEMA EXPERTO - SERVIDOR INICIADO ===~n'),
    format('Puerto: ~w~n', [Puerto]),
    format('Endpoint diagnóstico: http://localhost:~w/api/diagnosticar~n', [Puerto]),
    format('Endpoint reiniciar:   http://localhost:~w/api/reiniciar~n', [Puerto]),
    format('Endpoint fallas:      http://localhost:~w/api/fallas~n', [Puerto]),
    format('============================================~n~n').

:- initialization(iniciar_servidor).