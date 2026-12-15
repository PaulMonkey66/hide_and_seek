import { initializeApp } from 'firebase-admin/app';

initializeApp();

export { getStopDepartures } from './transit/getStopDepartures';
export { getTransitEta } from './transit/getTransitEta';
export { createGame, joinGame, updateLobbyAndStart } from './game/createGame';
export { roundTransition } from './game/roundTransitions';
