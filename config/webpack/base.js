const { resolve } = require("path");
const { webpackConfig, merge } = require("@rails/webpacker");
const babelConfig = require("@rails/webpacker/package/rules/babel");
const vueConfig = require("./loaders/vue");
const webpack = require("webpack");

const customConfig = {
  resolve: {
    extensions: [".css"],
  },
  module: {
    rules: [
      {
        test: /\.erb$/,
        loader: "rails-erb-loader",
      },
    ],
  },
  output: {
    library: ["Fennec"],
  },
  plugins: [
    new webpack.ProvidePlugin({
      $: ["jquery", "default"],
      jQuery: ["jquery", "default"],
    }),
  ],
  optimization: {
    runtimeChunk: false,
  },
  target: ["web", "es5"],
};

// Force babel-loader to transpile vue
babelConfig.exclude = /node_modules\/(?!(@vue|vue-loader)\/).*/;
babelConfig.include.push(/node_modules\/(@vue|vue-loader)\//);
babelConfig.include.push(resolve("plugins"));

module.exports = merge(vueConfig, webpackConfig, customConfig);
