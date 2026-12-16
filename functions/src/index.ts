import { initializeApp } from 'firebase-admin/app';

initializeApp();

export { getStopDepartures } from './transit/getStopDepartures';
export { getTransitEta } from './transit/getTransitEta';
export {
  createGame,
  deleteGame,
  joinGame,
  updateLobbyAndStart,
} from './game/createGame';
export { roundTransition } from './game/roundTransitions';
export { checkEndgame } from './location/checkEndgame';
export { questionAction } from './questions/questionActions';
export { onQuestionTimeout } from './questions/onQuestionTimeout';
