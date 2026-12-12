# JoyfeGame - Proyecto Web3 en Ethereum (Sepolia)

Este proyecto es un sistema de juego en blockchain programado en Solidity. La idea es tener una moneda propia (`JOY`), un control de acceso para decidir quien entra o quien queda baneado, y el contrato del juego donde los usuarios se registran, cambian ETH por monedas, compran objetos y se los pueden regalar entre ellos.

---

## Como funciona el proyecto

El sistema esta dividido en tres contratos inteligentes independientes que se comunican entre si dentro de la red de pruebas **Sepolia Testnet**:

1. **`JoyfeToken.sol` (`JOY`)**: Es la moneda del juego (un token estandar ERC-20 de OpenZeppelin con 18 decimales). Para evitar trampas, nadie puede crear monedas por su cuenta; solo el contrato del juego tiene permiso para emitir nuevos `JOY` cuando alguien los compra (si lo intenta otra persona, salta el error `NoAutorizado`).
2. **`JoyfeWhitelist.sol`**: Funciona como el portero del juego. Guarda el estado de cada usuario en tres niveles: `NoRegistrado`, `Permitido` o `Baneado`. Tanto el administrador (*Owner*) como el propio contrato del juego pueden dar paso o bloquear cuentas.
3. **`JoyfeGame.sol`**: Es el contrato principal donde organiza y plaifica toda la accion:
   - **Registro (`registrarse`)**: Si el usuario esta permitido en la whitelist, puede darse de alta con un alias y queda guardada su fecha de registro.
   - **Cambio de ETH a JOY (`comprarJoy`)**: Los jugadores envian `SepoliaETH` y reciben `1000 JOY` por cada `1 ETH`. Ademas, si el dinero acumulado en el contrato llega a `0.01 ETH` (`umbralRetirada`), se envia automaticamente a la cartera del administrador.
   - **Tienda de objetos (`crearItem`, `cambiarEstadoItem`, `comprarItem`)**: El administrador crea los objetos del catalogo y decide si estan disponibles. Para comprar uno, el jugador primero autoriza el gasto de sus tokens (`approve`) y luego ejecuta la compra.
   - **Consultas (`verPerfil`, `verCantidadItem`)**: Permite revisar los datos de cualquier jugador y cuantos objetos tiene en su inventario.
   - **Regalar objetos (`regalarItem`)**: Permite pasar un objeto de tu inventario a otro jugador que este activo y no este baneado.

---

## Contratos desplegados y verificados en Sepolia

Los tres contratos estan compilados con Solidity `v0.8.34+commit.80d5c536` (sin optimizacion, licencia MIT) y tienen el codigo fuente verificado publicamente en Etherscan:

| Contrato | Direccion | Enlace en Etherscan |
| :--- | :--- | :--- |
| **JoyfeToken** | `0xC7210CAdc3abB9d89846e5Ea86Ce9FcD9285FD26` | [Ver codigo verificado](https://sepolia.etherscan.io/address/0xC7210CAdc3abB9d89846e5Ea86Ce9FcD9285FD26#code) |
| **JoyfeWhitelist** | `0x150b4947108cb59c8Eb97a77cb0988eC202Dc217` | [Ver codigo verificado](https://sepolia.etherscan.io/address/0x150b4947108cb59c8Eb97a77cb0988eC202Dc217#code) |
| **JoyfeGame** | `0xe8C24EA808aF6370F4F99d55eF6f5a61edB2e65f` | [Ver codigo verificado](https://sepolia.etherscan.io/address/0xe8C24EA808aF6370F4F99d55eF6f5a61edB2e65f#code) |

---

## Orden de despliegue y configuracion

Si se quisiera volver a levantar el proyecto desde cero, los pasos son:

1. Desplegar **`JoyfeToken`** y **`JoyfeWhitelist`**.
2. Desplegar **`JoyfeGame`** indicandole en el constructor las direcciones de los dos contratos anteriores y el limite de retirada (`10000000000000000` wei, que equivale a `0.01 ETH`).
3. Ejecutar `cambiarContratoJuego(JoyfeGame)` en **`JoyfeToken`** para darle permiso de emitir tokens.
4. Ejecutar `configurarJuego(JoyfeGame)` en **`JoyfeWhitelist`** para conectar ambos contratos.

---

## Estructura del repositorio

```text
├── contracts/
│   ├── JoyfeToken.sol
│   ├── JoyfeWhitelist.sol
│   └── JoyfeGame.sol
├── evidencias/
│   └── F-01 ... F-10 (.png)
├── DATOS.md
└── README.md