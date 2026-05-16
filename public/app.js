// =====================================================================
// SISTEMA EXPERTO — DIAGNÓSTICO DE PC
// Frontend JavaScript (app.js)
// =====================================================================
// Controlador del chat: gestiona la comunicación stateless con el
// backend Prolog vía HTTP/JSON y renderiza la interfaz estilo Copilot.
//
// REGLA DE VALIDACIÓN IMPRESA:
// El flujo de preguntas es 100% determinista y lineal. El orden lo
// dicta el servidor Prolog según la matriz de descarte. Este script
// NO altera el orden: sólo envía "si" o "no" y renderiza la respuesta.
// =====================================================================

(function () {
    'use strict';

    // --- CONFIGURACIÓN ---
    const API_BASE = window.location.origin;
    const API_DIAGNOSTICAR = `${API_BASE}/api/diagnosticar`;
    const API_REINICIAR = `${API_BASE}/api/reiniciar`;

    // --- DICCIONARIO DE VIDEOS DE ASISTENCIA TÉCNICA POR FALLA ---
    // Las claves DEBEN coincidir exactamente con el nombre de falla
    // que retorna el servidor Prolog en el campo "falla" del JSON.
    const VIDEO_MAP = {
        'Nido de pacacas (Plaga de insectos)': 'https://www.youtube.com/embed/ntSZFhHRDa4',
        'Humedad por meterla a la pila':       'https://www.youtube.com/embed/aleEEKO1XJI',
        'Sobrecalentamiento':                  'https://www.youtube.com/embed/ITL_gV0nT7k',
        'Virus':                               'https://www.youtube.com/embed/H2hmu0qSVns',
        'RAM danada':                          'https://www.youtube.com/embed/rFFj4FPsJ-g',
        'Disco lleno':                         'https://www.youtube.com/embed/QjzAA-vRCp0',
        'Problemas de Internet':               'https://www.youtube.com/embed/jSLhGFdWbfI',
        'Fuente de poder danada':              'https://www.youtube.com/embed/GzBUzLetzJA',
        'Falla de Tarjeta Madre':              'https://www.youtube.com/embed/ZmJ1-RkwObc',
        'Falla de Disco Duro':                 'https://www.youtube.com/embed/4Vkpmv0lUeo'
    };

    // --- ESTADO DE LA SESIÓN ---
    const state = {
        respuestas: {},       // { "sintoma_atom": "si" | "no" }
        esperandoRespuesta: false,
        atributoActual: null, // átomo del síntoma que espera respuesta
        diagnosticoFinal: false,
        debugMode: false,
        preguntaNumero: 0
    };

    // --- REFERENCIAS AL DOM ---
    const dom = {
        messages:         document.getElementById('chat-messages'),
        input:            document.getElementById('chat-input'),
        btnSend:          document.getElementById('btn-send'),
        btnSi:            document.getElementById('btn-si'),
        btnNo:            document.getElementById('btn-no'),
        actionBtns:       document.getElementById('action-buttons'),
        btnNewDiag:       document.getElementById('btn-new-diagnosis'),
        btnDebug:         document.getElementById('btn-debug-toggle'),
        debugBar:         document.getElementById('debug-bar'),
        debugInfo:        document.getElementById('debug-info'),
        // --- Video de asistencia técnica ---
        supportVideo:     document.getElementById('support-video'),
        videoPlaceholder: document.getElementById('video-placeholder'),
        supportSubtitle:  document.getElementById('support-subtitle')
    };

    // =====================================================================
    // SANITIZACIÓN DE ENTRADA
    // =====================================================================
    // Mapea todas las variaciones de si/no a la cadena exacta esperada
    // por el backend Prolog. Cualquier otra entrada se rechaza.

    function sanitizarEntrada(raw) {
        const trimmed = raw.trim().toLowerCase();
        if (trimmed === 'si' || trimmed === 'sí') return 'si';
        if (trimmed === 'no') return 'no';
        return null; // entrada inválida
    }

    // =====================================================================
    // RENDERIZADO DE MENSAJES
    // =====================================================================

    function scrollToBottom() {
        requestAnimationFrame(() => {
            dom.messages.scrollTop = dom.messages.scrollHeight;
        });
    }

    function addMessage(text, type) {
        // type: 'system' | 'user' | 'error'
        const wrapper = document.createElement('div');
        wrapper.className = `message message-${type}`;

        const avatar = document.createElement('div');
        avatar.className = 'message-avatar';
        avatar.textContent = type === 'user' ? '👤' : (type === 'error' ? '⚠' : '🖥');

        const content = document.createElement('div');
        content.className = 'message-content';
        content.textContent = text;

        wrapper.appendChild(avatar);
        wrapper.appendChild(content);
        dom.messages.appendChild(wrapper);
        scrollToBottom();
        return wrapper;
    }

    function addTypingIndicator() {
        const wrapper = document.createElement('div');
        wrapper.className = 'message message-system';
        wrapper.id = 'typing-indicator';

        const avatar = document.createElement('div');
        avatar.className = 'message-avatar';
        avatar.textContent = '🖥';

        const content = document.createElement('div');
        content.className = 'message-content';

        const dots = document.createElement('div');
        dots.className = 'typing-indicator';
        dots.innerHTML = '<span></span><span></span><span></span>';

        content.appendChild(dots);
        wrapper.appendChild(avatar);
        wrapper.appendChild(content);
        dom.messages.appendChild(wrapper);
        scrollToBottom();
    }

    function removeTypingIndicator() {
        const indicator = document.getElementById('typing-indicator');
        if (indicator) indicator.remove();
    }

    // --- Tarjeta de Diagnóstico Final ---
    function renderDiagnosisCard(falla, gravedad, solucion) {
        const card = document.createElement('div');
        card.className = 'diagnosis-card';

        // Icono según gravedad
        const iconMap = {
            'Critica': '🔴',
            'Alta': '🟠',
            'Media': '🟡',
            'Baja': '🔵',
            'N/A': '⚪'
        };

        card.innerHTML = `
            <div class="diagnosis-card-header">
                <div class="diagnosis-card-icon" style="background: ${getSeverityBg(gravedad)}">
                    ${iconMap[gravedad] || '⚪'}
                </div>
                <div>
                    <h3>${escapeHtml(falla)}</h3>
                    <span class="severity-badge severity-${gravedad}">${escapeHtml(gravedad)}</span>
                </div>
            </div>
            <div class="diagnosis-card-body">
                ${escapeHtml(solucion)}
            </div>
            <div class="diagnosis-card-footer">
                <button class="btn-restart" id="btn-restart-card">
                    <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round">
                        <polyline points="1 4 1 10 7 10"/>
                        <path d="M3.51 15a9 9 0 1 0 2.13-9.36L1 10"/>
                    </svg>
                    Iniciar un nuevo diagnóstico
                </button>
            </div>
        `;

        dom.messages.appendChild(card);
        scrollToBottom();

        // Vincular botón de reinicio dentro de la tarjeta
        document.getElementById('btn-restart-card').addEventListener('click', reiniciarDiagnostico);
    }

    function getSeverityBg(gravedad) {
        const map = {
            'Critica': 'rgba(220, 38, 38, 0.12)',
            'Alta': 'rgba(249, 115, 22, 0.12)',
            'Media': 'rgba(234, 179, 8, 0.12)',
            'Baja': 'rgba(59, 130, 246, 0.12)',
            'N/A': 'rgba(100, 116, 139, 0.12)'
        };
        return map[gravedad] || map['N/A'];
    }

    function escapeHtml(text) {
        const div = document.createElement('div');
        div.textContent = text;
        return div.innerHTML;
    }

    // =====================================================================
    // DEPURACIÓN VISUAL
    // =====================================================================

    function updateDebugBar() {
        if (!state.debugMode) return;
        const totalResp = Object.keys(state.respuestas).length;
        const siCount = Object.values(state.respuestas).filter(v => v === 'si').length;
        const noCount = Object.values(state.respuestas).filter(v => v === 'no').length;
        dom.debugInfo.textContent =
            `Respuestas: ${totalResp} (si: ${siCount}, no: ${noCount}) | ` +
            `Pregunta #${state.preguntaNumero} | ` +
            `Atributo actual: ${state.atributoActual || '—'}`;
    }

    // =====================================================================
    // COMUNICACIÓN CON EL BACKEND
    // =====================================================================

    async function enviarAlServidor() {
        addTypingIndicator();
        setInputEnabled(false);

        try {
            const response = await fetch(API_DIAGNOSTICAR, {
                method: 'POST',
                headers: { 'Content-Type': 'application/json' },
                body: JSON.stringify({ respuestas: state.respuestas })
            });

            if (!response.ok) {
                throw new Error(`Error del servidor: ${response.status}`);
            }

            const data = await response.json();
            removeTypingIndicator();

            if (data.tipo === 'pregunta') {
                state.atributoActual = data.atributo;
                state.preguntaNumero++;
                state.esperandoRespuesta = true;
                addMessage(data.texto, 'system');
                setInputEnabled(true);
                showActionButtons(true);
                updateDebugBar();

            } else if (data.tipo === 'final') {
                state.diagnosticoFinal = true;
                state.esperandoRespuesta = false;
                state.atributoActual = null;
                renderDiagnosisCard(data.falla, data.gravedad, data.solucion);
                setInputEnabled(false);
                showActionButtons(false);
                updateDebugBar();

                // Cargar video de asistencia técnica según la falla diagnosticada
                cargarVideoAsistencia(data.falla);
            }

        } catch (error) {
            removeTypingIndicator();
            addMessage(`Error de conexión: ${error.message}. Verifique que el servidor Prolog esté activo en el puerto 8080.`, 'error');
            setInputEnabled(true);
        }
    }

    // =====================================================================
    // PROCESAMIENTO DE RESPUESTA DEL USUARIO
    // =====================================================================

    function procesarRespuesta(valor) {
        if (!state.esperandoRespuesta || !state.atributoActual) return;

        const sanitizado = sanitizarEntrada(valor);

        if (sanitizado === null) {
            addMessage('Por favor, ingresa una respuesta válida (si / no).', 'error');
            return;
        }

        // Mostrar la respuesta del usuario en el chat
        addMessage(sanitizado === 'si' ? 'Sí' : 'No', 'user');

        // Guardar en el estado
        state.respuestas[state.atributoActual] = sanitizado;
        state.esperandoRespuesta = false;
        showActionButtons(false);

        // Enviar al servidor para la siguiente iteración
        enviarAlServidor();
    }

    // =====================================================================
    // CONTROL DE UI
    // =====================================================================

    function setInputEnabled(enabled) {
        dom.input.disabled = !enabled;
        dom.btnSend.disabled = !enabled;
        if (enabled) {
            dom.input.focus();
        }
    }

    function showActionButtons(visible) {
        if (visible) {
            dom.actionBtns.classList.remove('hidden');
        } else {
            dom.actionBtns.classList.add('hidden');
        }
    }

    // =====================================================================
    // VIDEO DE ASISTENCIA TÉCNICA DINÁMICO
    // =====================================================================
    // Busca la falla en el diccionario VIDEO_MAP y actualiza el iframe
    // del panel lateral con una transición suave. Si la falla no tiene
    // video asociado, el placeholder permanece visible.

    function cargarVideoAsistencia(nombreFalla) {
        const url = VIDEO_MAP[nombreFalla];

        if (url) {
            // Actualizar src del iframe y hacerlo visible
            dom.supportVideo.src = url;
            dom.supportVideo.classList.add('visible');
            dom.videoPlaceholder.classList.add('hidden');

            // Actualizar el subtítulo del panel con el nombre de la falla
            if (dom.supportSubtitle) {
                dom.supportSubtitle.textContent = nombreFalla;
            }
        }
        // Si no hay URL para esta falla, el placeholder permanece activo
    }

    function limpiarVideoAsistencia() {
        // Ocultar iframe y detener reproducción
        dom.supportVideo.classList.remove('visible');
        dom.supportVideo.src = '';
        dom.videoPlaceholder.classList.remove('hidden');

        // Restaurar subtítulo por defecto
        if (dom.supportSubtitle) {
            dom.supportSubtitle.textContent = 'Mantenimiento Preventivo';
        }
    }

    // =====================================================================
    // REINICIO DE DIAGNÓSTICO
    // =====================================================================

    async function reiniciarDiagnostico() {
        // Limpiar estado local
        state.respuestas = {};
        state.esperandoRespuesta = false;
        state.atributoActual = null;
        state.diagnosticoFinal = false;
        state.preguntaNumero = 0;

        // Limpiar UI
        dom.messages.innerHTML = '';
        showActionButtons(false);
        dom.input.value = '';

        // Limpiar video de asistencia técnica
        limpiarVideoAsistencia();

        // Notificar al backend
        try {
            await fetch(API_REINICIAR, {
                method: 'POST',
                headers: { 'Content-Type': 'application/json' }
            });
        } catch (e) {
            // No bloquear si el reinicio del backend falla
        }

        updateDebugBar();

        // Mensaje de bienvenida e iniciar flujo
        addMessage(
            '¡Bienvenido al Sistema Experto de Diagnóstico de PC! ' +
            'Le haré una serie de preguntas sobre los síntomas que presenta su equipo. ' +
            'Responda "Sí" o "No" usando los botones o escribiendo en la caja de texto.',
            'system'
        );

        // Solicitar la primera pregunta al servidor
        enviarAlServidor();
    }

    // =====================================================================
    // EVENT LISTENERS
    // =====================================================================

    // Botón Enviar
    dom.btnSend.addEventListener('click', () => {
        const val = dom.input.value;
        if (val.trim() === '') return;
        procesarRespuesta(val);
        dom.input.value = '';
    });

    // Enter en el input
    dom.input.addEventListener('keydown', (e) => {
        if (e.key === 'Enter') {
            e.preventDefault();
            const val = dom.input.value;
            if (val.trim() === '') return;
            procesarRespuesta(val);
            dom.input.value = '';
        }
    });

    // Botones Sí / No
    dom.btnSi.addEventListener('click', () => procesarRespuesta('si'));
    dom.btnNo.addEventListener('click', () => procesarRespuesta('no'));

    // Botón Nuevo Diagnóstico (header)
    dom.btnNewDiag.addEventListener('click', reiniciarDiagnostico);

    // Botón Modo Depuración
    dom.btnDebug.addEventListener('click', () => {
        state.debugMode = !state.debugMode;
        dom.btnDebug.classList.toggle('active', state.debugMode);
        dom.debugBar.classList.toggle('hidden', !state.debugMode);
        updateDebugBar();
    });

    // =====================================================================
    // ARRANQUE INICIAL
    // =====================================================================
    reiniciarDiagnostico();

})();
