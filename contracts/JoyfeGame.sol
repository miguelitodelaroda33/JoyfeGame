// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/access/Ownable.sol";

// Funciones que vamos a usar del contrato JoyfeToken
interface IJoyfeToken {
    function mint(address para, uint256 cantidad) external;
    function transferFrom(address desde, address hacia, uint256 cantidad) external returns (bool);
}

// Funciones que vamos a usar del contrato JoyfeWhitelist
interface IJoyfeWhitelist {
    function permitirDireccion(address usuario) external;
    function banearDireccion(address usuario) external;
    function isAllowed(address usuario) external view returns (bool);
    function isBanned(address usuario) external view returns (bool);
}

/// @title JoyfeGame
/// @notice Contrato principal del juego: registro, compra de JOY, tienda e inventario.
contract JoyfeGame is Ownable {
    // Ficha de cada jugador (prohibido guardar datos personales reales)
    struct Jugador {
        string nick;
        uint256 fechaAlta;
        uint256 itemsComprados;
        bool registrado;
    }

    // Ficha de cada item de la tienda
    struct Item {
        string nombre;
        uint256 precioJoy;
        uint256 stock;
        bool activo;
    }

    // Tipo de cambio fijo: 1 ETH = 1000 JOY
    uint256 public constant TASA_CAMBIO = 1000;

    // Conexiones a los otros dos contratos
    IJoyfeToken public token;
    IJoyfeWhitelist public whitelist;

    // Cantidad de ETH a partir de la cual el dinero se envia solo al owner
    uint256 public umbralRetirada;

    // Contador para dar un numero (ID) a cada item nuevo
    uint256 public totalItems;

    // Tablas de datos (mappings)
    mapping(address => Jugador) private jugadores;
    mapping(uint256 => Item) public catalogo;
    mapping(address => mapping(uint256 => uint256)) private inventario; // jugador => idItem => cantidad

    // Eventos
    event JugadorRegistrado(address jugador, string nick);
    event JoyComprado(address jugador, uint256 ethPagado, uint256 joyRecibido);
    event ItemCreado(uint256 idItem, string nombre, uint256 precioJoy, uint256 stock);
    event ItemComprado(address jugador, uint256 idItem);
    event ItemRegalado(address deQuien, address paraQuien, uint256 idItem);
    event RetiradaAutomatica(address owner, uint256 ethEnviado);

    // Errores personalizados
    error JugadorNoPermitidoOBaneado(address jugador);
    error JugadorNoRegistrado(address jugador);
    error YaEstaRegistrado(address jugador);
    error ItemNoDisponible(uint256 idItem);
    error SinStock(uint256 idItem);
    error NoTienesEseItem(uint256 idItem);
    error ErrorEnTransferencia();

    // Modificador: comprueba que este permitido, no baneado y registrado
    modifier soloJugadorValido() {
        if (!whitelist.isAllowed(msg.sender) || whitelist.isBanned(msg.sender)) {
            revert JugadorNoPermitidoOBaneado(msg.sender);
        }
        if (!jugadores[msg.sender].registrado) {
            revert JugadorNoRegistrado(msg.sender);
        }
        _;
    }

    /// @notice Guarda las direcciones de los otros contratos y el umbral de retirada
    constructor(
        address _direccionToken,
        address _direccionWhitelist,
        uint256 _umbralRetirada
    ) Ownable(msg.sender) {
        token = IJoyfeToken(_direccionToken);
        whitelist = IJoyfeWhitelist(_direccionWhitelist);
        umbralRetirada = _umbralRetirada;
    }

    // --- FUNCIONES DEL OWNER (ADMINISTRADOR) ---

    /// @notice Permite a un jugador desde el contrato principal
    function permitirJugador(address _jugador) external onlyOwner {
        whitelist.permitirDireccion(_jugador);
    }

    /// @notice Banea a un jugador desde el contrato principal
    function banearJugador(address _jugador) external onlyOwner {
        whitelist.banearDireccion(_jugador);
    }

    /// @notice Crea un item nuevo en la tienda
    function crearItem(string calldata _nombre, uint256 _precioJoy, uint256 _stock) external onlyOwner {
        catalogo[totalItems] = Item({
            nombre: _nombre,
            precioJoy: _precioJoy,
            stock: _stock,
            activo: true
        });
        emit ItemCreado(totalItems, _nombre, _precioJoy, _stock);
        totalItems++;
    }

    /// @notice Activa o desactiva un item de la tienda
    function cambiarEstadoItem(uint256 _idItem, bool _activo) external onlyOwner {
        catalogo[_idItem].activo = _activo;
    }

    // --- FUNCIONES DE LOS JUGADORES ---

    /// @notice El jugador se registra con su nick si esta en la whitelist
    function registrarse(string calldata _nick) external {
        if (!whitelist.isAllowed(msg.sender) || whitelist.isBanned(msg.sender)) {
            revert JugadorNoPermitidoOBaneado(msg.sender);
        }
        if (jugadores[msg.sender].registrado) {
            revert YaEstaRegistrado(msg.sender);
        }

        jugadores[msg.sender] = Jugador({
            nick: _nick,
            fechaAlta: block.timestamp,
            itemsComprados: 0,
            registrado: true
        });

        emit JugadorRegistrado(msg.sender, _nick);
    }

    /// @notice Cambia ETH por tokens JOY y dispara la retirada si se llega al umbral
    function comprarJoy() external payable soloJugadorValido {
        if (msg.value == 0) {
            revert ErrorEnTransferencia();
        }

        // Calculamos cuantos JOY le tocan y los minteamos
        uint256 joyGanados = msg.value * TASA_CAMBIO;
        token.mint(msg.sender, joyGanados);

        emit JoyComprado(msg.sender, msg.value, joyGanados);

        // Comprobamos si el contrato ya acumulo suficiente ETH para enviarlo al owner
        revisarYRetirarEth();
    }

    /// @notice Compra un item gastando JOY (requiere haber hecho approve antes en JoyfeToken)
    function comprarItem(uint256 _idItem) external soloJugadorValido {
        Item storage item = catalogo[_idItem];

        if (!item.activo) {
            revert ItemNoDisponible(_idItem);
        }
        if (item.stock == 0) {
            revert SinStock(_idItem);
        }

        // Cobramos los JOY del jugador hacia este contrato
        bool pagado = token.transferFrom(msg.sender, address(this), item.precioJoy);
        if (!pagado) {
            revert ErrorEnTransferencia();
        }

        // Restamos stock y sumamos el item al inventario del jugador
        item.stock -= 1;
        jugadores[msg.sender].itemsComprados += 1;
        inventario[msg.sender][_idItem] += 1;

        emit ItemComprado(msg.sender, _idItem);
    }

    /// @notice [Funcionalidad libre F-10] Regala un item de tu inventario a otro jugador
    function regalarItem(address _amigo, uint256 _idItem) external soloJugadorValido {
        if (!whitelist.isAllowed(_amigo) || whitelist.isBanned(_amigo)) {
            revert JugadorNoPermitidoOBaneado(_amigo);
        }
        if (!jugadores[_amigo].registrado) {
            revert JugadorNoRegistrado(_amigo);
        }
        if (inventario[msg.sender][_idItem] == 0) {
            revert NoTienesEseItem(_idItem);
        }

        inventario[msg.sender][_idItem] -= 1;
        inventario[_amigo][_idItem] += 1;

        emit ItemRegalado(msg.sender, _amigo, _idItem);
    }

    // --- FUNCIONES DE CONSULTA (GRATIS, NO GASTAN GAS) ---

    /// @notice Muestra el perfil completo de un jugador
    function verPerfil(address _jugador) external view returns (Jugador memory) {
        return jugadores[_jugador];
    }

    /// @notice Muestra cuantas unidades de un item concreto tiene un jugador
    function verCantidadItem(address _jugador, uint256 _idItem) external view returns (uint256) {
        return inventario[_jugador][_idItem];
    }

    // --- FUNCION INTERNA ---

    /// @dev Si el saldo del contrato alcanza el umbral, lo transfiere al owner
    function revisarYRetirarEth() internal {
        uint256 saldoActual = address(this).balance;
        if (saldoActual >= umbralRetirada) {
            (bool enviado, ) = payable(owner()).call{value: saldoActual}("");
            if (!enviado) {
                revert ErrorEnTransferencia();
            }
            emit RetiradaAutomatica(owner(), saldoActual);
        }
    }
}