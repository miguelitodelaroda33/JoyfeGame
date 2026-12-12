// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/access/Ownable.sol";

/// @title JoyfeWhitelist
/// @notice Controla que direcciones tienen permiso para jugar o estan baneadas.
contract JoyfeWhitelist is Ownable {
    // Los 3 estados posibles de una direccion
    enum Estado {
        SinRegistrar,
        Permitido,
        Baneado
    }

    // Direccion del contrato JoyfeGame
    address public contratoJuego;

    // Guarda el estado de cada direccion
    mapping(address => Estado) private estados;

    // Eventos
    event EstadoCambiado(address usuario, Estado nuevoEstado);
    event JuegoVinculado(address contratoJuego);

    // Errores personalizados
    error SinPermiso(address quienLlama);
    error UsuarioBaneado(address usuario);

    // Modificador: deja pasar al owner o al contrato JoyfeGame
    modifier soloOwnerOJuego() {
        if (msg.sender != owner() && msg.sender != contratoJuego) {
            revert SinPermiso(msg.sender);
        }
        _;
    }

    constructor() Ownable(msg.sender) {}

    /// @notice Vincula el contrato JoyfeGame para que pueda dar de alta y banear
    function configurarJuego(address _contratoJuego) external onlyOwner {
        contratoJuego = _contratoJuego;
        emit JuegoVinculado(_contratoJuego);
    }

    /// @notice Da permiso a una direccion (falla si esta baneada)
    function permitirDireccion(address _usuario) external soloOwnerOJuego {
        if (estados[_usuario] == Estado.Baneado) {
            revert UsuarioBaneado(_usuario);
        }
        estados[_usuario] = Estado.Permitido;
        emit EstadoCambiado(_usuario, Estado.Permitido);
    }

    /// @notice Banea a una direccion para que no pueda jugar
    function banearDireccion(address _usuario) external soloOwnerOJuego {
        estados[_usuario] = Estado.Baneado;
        emit EstadoCambiado(_usuario, Estado.Baneado);
    }

    /// @notice Quita el baneo a una direccion (solo el owner puede hacerlo)
    function desbanearDireccion(address _usuario) external onlyOwner {
        estados[_usuario] = Estado.Permitido;
        emit EstadoCambiado(_usuario, Estado.Permitido);
    }

    /// @notice Devuelve true si la direccion tiene permiso para jugar
    function isAllowed(address _usuario) external view returns (bool) {
        return estados[_usuario] == Estado.Permitido;
    }

    /// @notice Devuelve true si la direccion esta baneada
    function isBanned(address _usuario) external view returns (bool) {
        return estados[_usuario] == Estado.Baneado;
    }
}