process.env.NODE_ENV = process.env.NODE_ENV || "development";

const webpackConfig = require("./base");

// webpacker still passes `https`, which webpack-dev-server 5 rejects
if (webpackConfig.devServer) {
  delete webpackConfig.devServer.https;
}

module.exports = webpackConfig;
