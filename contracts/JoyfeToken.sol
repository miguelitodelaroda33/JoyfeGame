// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import "@openzeppelin/contracts/access/Ownable.sol";

/// @title JoyfeToken
/// @notice Moneda oficial del juego JoyfeGame (simbolo JOY).
contract JoyfeToken is ERC20, Ownable {
    // Direccion del contrato JoyfeGame, unico autorizado a crear tokens
    address public contratoJuego;

    // Eventos para registrar cambios importantes
    event JuegoActualizado(address nuevoJuego);

    // Error personalizado si alguien no autorizado intenta crear tokens
    error NoAutorizado(address quienLlama);

    // Modificador: solo deja pasar al contrato JoyfeGame
    modifier soloJuego() {
        if (msg.sender != contratoJuego) {
            revert NoAutorizado(msg.sender);
        }
        _;
    }

    // Constructor: crea el token con nombre y simbolo, y define al owner
    constructor() ERC20("Joyfe Token", "JOY") Ownable(msg.sender) {}

    /// @notice El owner indica cual es la direccion del contrato JoyfeGame
    function cambiarContratoJuego(address _nuevoJuego) external onlyOwner {
        if (_nuevoJuego == address(0)) {
            revert NoAutorizado(_nuevoJuego);
        }
        contratoJuego = _nuevoJuego;
        emit JuegoActualizado(_nuevoJuego);
    }

    /// @notice Crea tokens nuevos para un jugador (solo puede llamarla JoyfeGame)
    function mint(address _para, uint256 _cantidad) external soloJuego {
        _mint(_para, _cantidad);
    }
}